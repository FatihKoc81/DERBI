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

## Pas denemesi için sahayı kurar: pasör topla, alıcı belirtilen yerde/hızda, diğerleri verilen yerlerde.
func _pass_setup(m: Node, passer: Footballer, q: Footballer, ppos: Vector3, qpos: Vector3, qvel: Vector3, opp_pos: Array) -> void:
	m.state = "play"
	m.state_t = 10.0
	m.shot_live = false
	m.pass_target = null
	m.offside_flag = null
	m.kick_lock = 0.0
	m.game_time = 300.0
	var d: float = m.dir_of(passer.team)
	var i := 0
	for o in m.teams[1 - passer.team]:
		o.vel = Vector3.ZERO
		o.anim = "run"
		o.stun = 0.0
		o.position = opp_pos[i] if i < opp_pos.size() else Vector3(d * 46.0, 0, -32.0 + i * 6.4)
		if o.role == "GK":
			o.position = m.own_goal(o.team) + Vector3(-m.dir_of(o.team) * 1.0, 0, 0)
		i += 1
	var k := 0
	for mt in m.teams[passer.team]:
		if mt == passer or mt == q:
			continue
		mt.vel = Vector3.ZERO
		mt.position = Vector3(-d * 30.0 + k * 3.0 * d, 0, -33.0 if k % 2 == 0 else 33.0)   # uzak kenarlarda
		if mt.role == "GK":
			mt.position = m.own_goal(mt.team) + Vector3(d * 1.0, 0, 0)
		k += 1
	passer.position = ppos
	passer.vel = Vector3.ZERO
	passer.anim = "run"
	passer.stun = 0.0
	passer.touch_cd = 0.0
	q.position = qpos
	q.vel = qvel
	q.anim = "run"
	q.stun = 0.0
	q.touch_cd = 0.0
	if qvel.length() > 0.1:
		q.facing = atan2(qvel.x, qvel.z)
		q.run_t = 3.0
		q.run_cd = 0.0
		q.run_goal = qpos + qvel.normalized() * 30.0
	else:
		q.run_t = 0.0
	var to_q: Vector3 = q.position - passer.position
	to_q.y = 0
	passer.facing = atan2(to_q.x, to_q.z)
	m.holder = passer
	m.last_touch = passer
	m.ball.position = passer.position + passer.forward() * 0.45 + Vector3(0, 0.14, 0)
	m.ball.vel = Vector3.ZERO
	m.ball.spin = Vector3.ZERO
	if passer.team == m.human_team:
		m._set_controlled(passer)

## Pası atar ve sonucu izler: [alıcı aldı mı, süre, alış noktası, kim aldı]
func _pass_watch(m: Node, q: Footballer, frames: int) -> Array:
	for f in frames:
		await physics_frame
		if m.holder != null:
			return [m.holder == q, f / 60.0, m.holder.position, "%s(%d %s)" % [m.holder.pname, m.holder.team, m.holder.role]]
		if m.state != "play":
			return [false, f / 60.0, q.position, "durum " + m.state]
	return [false, frames / 60.0, q.position, "kimse"]

func _dokun(b: Control) -> void:
	var p := root.get_screen_transform() * (b.get_global_transform_with_canvas() * (b.size * 0.5))
	for bas in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = p
		e.pressed = bas
		Input.parse_input_event(e)
		for i in 3:
			await process_frame

func _bas(tus: int) -> void:
	for bas in [true, false]:
		_pad_button(tus, bas)
		for i in 3:
			await process_frame

## 3.37: takım değişikliği iki taraf için de dokunarak ve kolla çalışır; seçilen takım önizlemeye gider (maça gittiği aşağıda denenir).
func _takim_testi(gs: Node, menu: Node) -> bool:
	var once := [gs.home_team, gs.away_team]
	for yan in 2:
		var kart: Dictionary = menu.home_card if yan == 0 else menu.away_card
		var al := func() -> int: return gs.home_team if yan == 0 else gs.away_team
		gs.home_team = Ligler.varsayilan()[0]
		gs.away_team = Ligler.varsayilan()[1]
		# SANTRA ekranı -> TAKIMLAR -> ok (dokunarak)
		menu.plan_tab = "mac"
		menu.show_page("plan")
		await process_frame
		await process_frame
		await _dokun(menu.pages["plan"].get_meta("m0"))
		var t0: int = al.call()
		await _dokun(kart.next)
		if menu.cur_page != "teams" or al.call() == t0 or al.call() != Ligler.kaydir(t0, 1):
			_fail(["Dokununca takım değişmedi: yan %d, %d -> %d, sayfa %s" % [yan, t0, al.call(), menu.cur_page]])
			return false
		# TAKIM DEĞİŞTİR -> ülke -> lig -> takım (dokunarak)
		await _dokun(kart.sec)
		var pg: Control = menu.pages["sec"]
		await _dokun((pg.get_meta("ulkeler") as Array)[1])
		await _dokun((pg.get_meta("ligler") as Array)[mini(1, (pg.get_meta("ligler") as Array).size() - 1)])
		await process_frame
		var hedef: int = Ligler.ligler[menu.sec_lig].takimlar[2]
		await _dokun((pg.get_meta("hucre") as Array)[2])
		if al.call() != hedef or menu.cur_page != "teams":
			_fail(["Ülke/lig/takım seçimi dokunarak olmadı: yan %d, %d yerine %d" % [yan, hedef, al.call()]])
			return false
		# Kol: X / Y ile seçim açılır, sağ omuz ülke değiştirir, A seçer
		menu.show_page("teams")
		await _bas(JOY_BUTTON_X if yan == 0 else JOY_BUTTON_Y)
		await _bas(JOY_BUTTON_RIGHT_SHOULDER)
		await _bas(JOY_BUTTON_DPAD_RIGHT)
		hedef = Ligler.ligler[menu.sec_lig].takimlar[1]
		await _bas(JOY_BUTTON_A)
		if al.call() != hedef or menu.cur_page != "teams":
			_fail(["Takım kolla seçilemedi: yan %d, %d yerine %d (sayfa %s)" % [yan, hedef, al.call(), menu.cur_page]])
			return false
		# Kol: DEVAM'dan yön tuşlarıyla karttaki her düğmeye ulaşılır ve ok takımı değiştirir
		var gorulen := {}
		var kuyruk: Array = [menu.pages["teams"].get_meta("first")]
		while not kuyruk.is_empty():
			var c: Control = kuyruk.pop_back()
			if gorulen.has(c):
				continue
			gorulen[c] = true
			for sd in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				var np: NodePath = c.get_focus_neighbor(sd)
				if not np.is_empty():
					kuyruk.append(c.get_node(np))
		for ad in ["prev", "next", "sec"]:
			if not gorulen.has(kart[ad]):
				_fail(["Kolla takım düğmesine ulaşılamıyor: yan %d %s" % [yan, ad]])
				return false
		(kart.prev as Button).grab_focus()
		t0 = al.call()
		await _bas(JOY_BUTTON_A)
		if al.call() != Ligler.kaydir(t0, -1):
			_fail(["Kolla ok takımı değiştirmedi: yan %d" % yan])
			return false
		menu.show_page("plan")
		await process_frame
		if menu.kahraman_id[yan] != al.call():
			_fail(["Seçilen takım önizlemeye gitmedi: yan %d" % yan])
			return false
	print("TAKIM SEÇİMİ OK: dokunma ve kol, iki taraf")
	gs.home_team = once[0]
	gs.away_team = once[1]
	return true

## 3.37: ülke/lig verisi, her ligin fikstürü ve kupası, eski ve sırası kaymış kayıtlar
func _lig_testi(gs: Node) -> bool:
	var adlar := {}
	for t: Dictionary in Teams.list():
		if adlar.has(t.anahtar) or str(t.short).length() > 4 or str(t.name).length() < 3 and t.name != "OB":
			_fail(["Kulüp verisi bozuk: %s" % t.anahtar])
			return false
		adlar[t.anahtar] = true
	if Ligler.GERCEK and (Ligler.ulkeler[0].ligler.size() != 2 or Ligler.ligler[0].takimlar.size() != 18 or Ligler.ligler[1].takimlar.size() != 20 or Ligler.ulkeler.size() < 40):
		_fail(["Süper Lig 18, 1. Lig 20 kulüp olmalı"])
		return false
	for l: Dictionary in Ligler.ligler:
		var n: int = l.takimlar.size()
		var ti: int = l.takimlar[n - 1]
		var st := Competition.league_new(ti)
		var cift := {}
		for hafta: Array in st.fixtures:
			var oynayan := {}
			for g: Array in hafta:
				oynayan[g[0]] = true
				oynayan[g[1]] = true
				cift["%d-%d" % [g[0], g[1]]] = true
			if oynayan.size() != n:
				_fail(["%s fikstüründe haftada herkes oynamıyor" % l.ad])
				return false
		if n % 2 or st.fixtures.size() != Competition.league_info(ti)[1] or cift.size() != n / 2 * st.fixtures.size() or Competition.table(st).size() != n:
			_fail(["%s fikstürü tutarsız: %d kulüp, %d hafta" % [l.ad, n, st.fixtures.size()]])
			return false
		var kp := Competition.cup_teams(ti)
		if kp.size() not in [8, 16] or not kp.has(ti):
			_fail(["%s kupası %d kulüp" % [l.ad, kp.size()]])
			return false
		for a: int in l.takimlar:          # aynı ligde hiçbir maçta formalar karışmaz
			for b: int in l.takimlar:
				if a != b and Teams.forma_karisir(Teams.get_team(a), Teams.match_kit(a, b)):
					_fail(["Formalar karışıyor: %s - %s" % [Ligler.anahtar(a), Ligler.anahtar(b)]])
					return false
	# 8 kulüplük kupa çeyrek finalle başlar
	var kk := Competition.cup_new(Ligler.ligler[Ligler.ligler.size() - 1].takimlar[0])
	if Competition.cup_round_name(kk) != "SON 16":
		_fail(["Kupa tur adı yanlış"])
		return false
	# Eski kayıt (3.36 ve öncesi): anahtar yok, 16 uydurma kulüp; aynen sürer
	var eski := Competition.league_new(3)
	Competition.league_play_week(eski)
	var kopya: Dictionary = eski.duplicate(true)
	if Competition.esle(kopya, {}) != eski:
		_fail(["Eski lig kaydı bozuldu"])
		return false
	# Sıra kayarsa kulüpler anahtarla bulunur
	var cup := Competition.cup_new(Ligler.varsayilan()[0])
	Competition.cup_play_round(cup)
	var lig := Competition.league_new(Ligler.varsayilan()[0])
	Competition.league_play_week(lig)
	for st: Dictionary in [cup, lig]:
		var ank := {}
		var ilk: Array = st.fixtures if st.has("fixtures") else st.rounds
		for i: int in Competition.takimlar(ilk[0]):
			ank[i + 1000] = Ligler.anahtar(i)
		var kayik: Dictionary = st.duplicate(true)
		kayik.team = int(kayik.team) + 1000
		for tur: Array in (kayik.fixtures if st.has("fixtures") else kayik.rounds):
			for g: Array in tur:
				g[0] += 1000
				g[1] += 1000
		kayik.last.home += 1000
		kayik.last.away += 1000
		if st.has("scorers"):
			var sc := {}
			for key: String in st.scorers:
				sc["%d|%s" % [int(key.get_slice("|", 0)) + 1000, key.get_slice("|", 1)]] = st.scorers[key]
			kayik.scorers = sc
		else:
			for tur: Array in kayik.results:
				for e: Dictionary in tur:
					e.winner += 1000
		if Competition.esle(kayik, ank) != st:
			_fail(["Kayıttaki kulüpler sıra değişince bulunamadı"])
			return false
		if not Competition.esle(st.duplicate(true), {int(st.team): "TR/Yok"}).is_empty():
			_fail(["Listede olmayan kulüplü kayıt temizlenmedi"])
			return false
	print("LİGLER OK: %d ülke, %d lig, %d kulüp" % [Ligler.ulkeler.size(), Ligler.ligler.size(), Teams.count()])
	return true

func _run() -> void:
	seed(20261226)   # deterministic regression, live matches still randomized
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
		for pg in ["teams", "sec", "forma", "plan", "league", "cup", "tactics", "settings", "squad", "main"]:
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
	for step in [[JOY_BUTTON_DPAD_RIGHT, "league_tile"], [JOY_BUTTON_DPAD_LEFT, "quick_tile"], [JOY_BUTTON_A, "teams"], [JOY_BUTTON_A, "forma"], [JOY_BUTTON_A, "plan"], [JOY_BUTTON_B, "forma"], [JOY_BUTTON_B, "teams"]]:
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
	for tb in ["mac", "taktik", "istatistik", "form", "kadro"]:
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
	# 3.36: forma seçimi her takım için üç ayrı forma verir ve maça seçilen forma gider
	for ti in Teams.count():
		for a in 3:
			for b in a:
				if Teams.kit_distance(Teams.forma(ti, a), Teams.forma(ti, b)) < 0.3:
					_fail(["Formalar birbirinden ayrılmıyor: takım %d (%d, %d)" % [ti, a, b]])
					return
	gs.formalar = [2, -1]
	var mf: Array = gs.maclik_formalar()
	if not mf[0].get("kit_third", false) or Teams.forma_karisir(mf[0], mf[1]):
		_fail(["Seçilen forma maça gitmiyor ya da karışıyor"])
		return
	gs.formalar = [-1, -1]
	print("MENU 2.3 OK: sekmeler, kadro, kol düzeni")
	if not await _takim_testi(gs, menu):
		return
	# Güncelleme: sürüm seçimi + AYARLAR'daki kart (B kartı kapatır, sayfa değişmez)
	var valid_asset := {"name": Updater.ASSET_NAME, "browser_download_url": Updater.DOWNLOAD_URL, "state": "uploaded", "size": 4096, "digest": "sha256:" + "a".repeat(64)}
	var valid_rel := {"tag_name": Updater.RELEASE_TAG, "body": "versionCode=%d" % (gs.VERSION_CODE + 2), "assets": [valid_asset]}
	var pick: Dictionary = Updater.pick_release([valid_rel], gs.VERSION_CODE)
	if pick.get("code", 0) != gs.VERSION_CODE + 2 or not Updater.pick_release([valid_rel], gs.VERSION_CODE + 2).is_empty():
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

	if not _lig_testi(gs):
		return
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
		if int(r.o) != tbl.size() - 1:
			_fail(["Ligde %s %d maç oynadı" % [Teams.get_team(r.team).name, r.o]])
			return
	var sc_total := 0
	for k in lg.scorers:
		sc_total += int(lg.scorers[k])
	var pairs := {}
	for w in lg.fixtures:
		for g in w:
			pairs["%d-%d" % [mini(g[0], g[1]), maxi(g[0], g[1])]] = true
	if not lg.done or tbl.size() != 16 or games != 16 * 15 or pairs.size() != 16 * 15 / 2 or sc_total != gl:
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
	m.rng.seed = 20261226
	await physics_frame
	m.time_rate = m.HALF_GAME / HALF_REAL
	var states := {}
	var holders := 0
	var last_holder = null
	var sim_runs := 0
	var sim_run := {}
	var frames := 0
	var max_frames := int((HALF_REAL * 2.0 + 240.0) * 60.0)   # golcü maçta sevinç+tekrar süresi için pay
	while m.state != "fulltime" and frames < max_frames:
		await physics_frame
		frames += 1
		states[m.state] = true
		if m.state == "restart":
			states["r_" + m.restart_kind] = true
		if m.holder != last_holder and m.holder != null:
			holders += 1
			last_holder = m.holder
		for q in m.players:
			if q.run_t > 0.0 and not sim_run.get(q, false):
				sim_runs += 1
			sim_run[q] = q.run_t > 0.0
		var b: Vector3 = m.ball.position
		if is_nan(b.x) or is_nan(b.y) or absf(b.x) > 80 or absf(b.z) > 60 or b.y > 60:
			_fail(["Top geçersiz konumda: %s (durum %s)" % [b, m.state]])
			return
	var st: Dictionary = m.stats
	print("SIM: %d kare, skor %d-%d, şut %s, isabet %s, pas %s, faul %s, korner %s, top sahibi değişimi %d" % [frames, m.score[0], m.score[1], st.shots, st.on_target, st.passes, st.fouls, st.corners, holders])
	var pok := [0, 0]
	var ptot := [0, 0]
	for q in m.players:
		ptot[q.team] += q.ms.pas
		pok[q.team] += q.ms.pas_ok
	print("SIM PAS: isabet %d/%d ve %d/%d, savunma arkasına koşu %d" % [pok[0], ptot[0], pok[1], ptot[1], sim_runs])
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
	if sim_runs < 5:
		f.append("YZ savunma arkasına koşu yapmıyor: %d" % sim_runs)
	if ptot[0] + ptot[1] > 0 and float(pok[0] + pok[1]) / float(ptot[0] + ptot[1]) < 0.6:
		f.append("Pas isabeti düşük: %s/%s" % [pok, ptot])
	if holders < 30:
		f.append("Top sahibi az değişti: %d" % holders)
	if not (states.has("r_throw_in") or states.has("r_goal_kick") or states.has("r_corner") or states.has("r_free_kick") or states.has("goal") or st.on_target[0] + st.on_target[1] > 0):
		f.append("Hiç duran top, gol ya da isabetli şut olmadı")
	var mapped := [0,0]
	var on_goal := [0,0]
	for entry in m.shot_map:
		mapped[entry.team] += 1
		if entry.outcome != "miss": on_goal[entry.team] += 1
	if mapped != st.shots or on_goal != st.on_target:
		f.append("Şut haritası ve maç sayacı farklı")
	print("SHOT MAP ",mapped," on target ",on_goal)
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
	c.rng.seed = 20261227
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
	c.game_time = c.half_end(2) + 60.0 - 0.5   # uzatma testi: normal süre hemen biter (son saniye golü testi bozmasın)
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
	so.rng.seed = 20261228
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
	pm.rng.seed = 20261229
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
	aw.rng.seed = 20261230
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
	h.rng.seed = 20261231
	for i in 5:
		await physics_frame
	if h.controlled == null:
		_fail(["İnsan takımı için kontrol edilen oyuncu yok"])
		return
	# Tanıtım: A ile geç, sonra santra
	if h.state != "intro":
		_fail(["Maç tanıtımla başlamadı (durum %s)" % h.state])
		return
	# 3.33 tören kamerası: çekim içinde en çok 6 derece/sn döner ve 3 m/sn'den hızlı gitmez; çekimler arası kesmedir
	var t_ob: Transform3D = h.camera.transform
	var t_hiz := 0.0
	var t_don := 0.0
	var t_kes := 0
	for i in 40:
		await physics_frame
	for sn in [1.0, 4.6, 8.0, 11.6]:
		h.state_t = sn
		for i in 2:
			await physics_frame
		t_ob = h._ip_cam_cur
		t_kes += 1
		for i in 40:
			await physics_frame
			var tc: Transform3D = h._ip_cam_cur
			t_hiz = maxf(t_hiz, tc.origin.distance_to(t_ob.origin) * 60.0)
			t_don = maxf(t_don, rad_to_deg(tc.basis.get_rotation_quaternion().angle_to(t_ob.basis.get_rotation_quaternion())) * 60.0)
			t_ob = tc
	if t_hiz > 6.0 or t_don > 6.0 or h.state != "intro":
		_fail(["Tören kamerası hızlı: %.1f m/sn, %.1f derece/sn (%s)" % [t_hiz, t_don, h.state]])
		return
	print("TOREN KAMERA OK: en hızlı %.1f m/sn, %.1f derece/sn, toplam %.1f sn" % [t_hiz, t_don, h._toren_sure()])
	# tek dokunuşla geçilir
	h.dokun()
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
	# 3.32 yüzler: her ten için kafa ve her saç biçimi yüklenebilmeli, takımda kafalar çeşitli olmalı
	for kl in PlayerModel.KAFA:
		for kn in kl:
			if not ResourceLoader.exists("res://assets/players/kafa_%d.res" % kn):
				_fail(["Kafa ağı yok: %d" % kn])
				return
	for sb in 5:
		for sl in 2:
			if not ResourceLoader.exists("res://assets/players/sac_%d_%d.res" % [sb, sl]):
				_fail(["Saç ağı yok: %d %d" % [sb, sl]])
				return
	for tk in 4:
		var kafalar := {}
		for d in Teams.squad(tk).slice(0, 11):
			var ym := PlayerModel.new()
			root.add_child(ym)
			ym.build(d.look, {}, 0, false)
			if ym.face_inst == null or ym.face_inst.mesh == null:
				_fail(["Yakın çekim yüzü kurulamadı"])
				return
			kafalar[ym.face_inst.mesh.resource_path] = true
			ym.free()
		if kafalar.size() < 4:
			_fail(["Takım %d yüzleri birbirine benziyor (%d ayrı kafa)" % [tk, kafalar.size()]])
			return
		print("YUZ OK: takım %d, ilk 11'de %d ayrı kafa" % [tk, kafalar.size()])
	# Koşuda ayak kayması (3.8): yere değen ayak 6 m/s koşuda yere göre neredeyse durmalı
	var fm := PlayerModel.new()
	root.add_child(fm)
	fm.build({"hair_style": 0, "hair_color": 1, "skin": 0}, {"shirt": Color(1, 0, 0), "shirt2": Color(1, 1, 1), "pattern": 0, "trim": Color(1, 1, 1), "shorts": Color(1, 1, 1), "socks": Color(1, 0, 0)}, 1, false)
	var fsk: Skeleton3D = fm.skel
	var ffw := (fm.global_transform.basis * Vector3(0, 0, 1)).normalized()
	var fsm := []
	var fph := 0.0
	for i in 480:
		fph += (4.6 + 0.75 * 6.0) / 240.0
		fm.pose("run", 0.0, fph, 6.0, 1.0, Vector2.ZERO, Vector2(0, 6.0), Vector2.ZERO, 0)
		fsm.append([fsk.global_transform * fsk.get_bone_global_pose(PlayerModel.B_FOOT_L).origin, fsk.global_transform * fsk.get_bone_global_pose(PlayerModel.B_FOOT_R).origin])
	var fy := 9.0
	for e in fsm:
		fy = minf(fy, minf((e[0] as Vector3).y, (e[1] as Vector3).y))
	var fslip := 0.0
	var fn := 0
	for i in range(1, fsm.size()):
		for k in 2:
			var b: Vector3 = fsm[i][k]
			if b.y < fy + 0.02:
				var gv: Vector3 = (b - (fsm[i - 1][k] as Vector3)) * 240.0 + ffw * 6.0
				fslip += Vector2(gv.x, gv.z).length()
				fn += 1
	fm.queue_free()
	fslip /= maxf(fn, 1)
	if fslip > 1.2 or fn < 60:
		_fail(["Koşuda ayak yerde kayıyor: %.2f m/s (%d kare)" % [fslip, fn]])
		return
	print("FOOT PLANT OK: 6 m/s koşuda yere basan ayak %.2f m/s kayıyor" % fslip)
	# 3.4 dokunuşlu top sürme: kolla depar, sonra 90° dönüş; top kaybedilmez, ayaktan 2 m'den fazla uzaklaşmaz, dokunuş sayısı makul
	var dp = h.controlled
	for o in h.teams[1 - dp.team]:
		if o.role != "GK":
			o.position = Vector3(-h.dir_of(dp.team) * 45.0, 0, -30.0 + 3.0 * o.get_index())
			o.vel = Vector3.ZERO
	h.state = "play"
	h.state_t = 10.0
	h.pass_target = null
	h.kick_lock = 0.0
	dp.position = Vector3(0, 0, 0)
	dp.vel = Vector3.ZERO
	h.ball.position = dp.position + dp.forward() * 0.5 + Vector3(0, 0.11, 0)
	h.ball.vel = Vector3.ZERO
	h._gain(dp)
	var t0: int = h.drib_touches
	var dmax := 0.0
	var lost := false
	var kirma := 0.0        # 3.35: top ayak yetişmeyecek kadar uzaktayken yön değiştiremez
	var bp: Vector3 = h.ball.position
	var bd := Vector3.ZERO
	_pad_axis(JOY_AXIS_LEFT_X, h.dir_of(dp.team))
	_pad_button(JOY_BUTTON_RIGHT_SHOULDER, true)
	for i in 180:
		if i == 110:
			_pad_axis(JOY_AXIS_LEFT_X, 0.0)
			_pad_axis(JOY_AXIS_LEFT_Y, 1.0)
		await physics_frame
		if h.holder != dp:
			lost = true
			break
		dmax = maxf(dmax, Vector2(h.ball.position.x - dp.position.x, h.ball.position.z - dp.position.z).length())
		var ad: Vector3 = h.ball.position - bp
		ad.y = 0.0
		if ad.length() > 0.01:
			if bd != Vector3.ZERO and Vector2(h.ball.position.x - dp.position.x, h.ball.position.z - dp.position.z).length() > 1.0:
				kirma = maxf(kirma, rad_to_deg(bd.angle_to(ad)))
			bd = ad
		bp = h.ball.position
	_pad_axis(JOY_AXIS_LEFT_X, 0.0)
	_pad_axis(JOY_AXIS_LEFT_Y, 0.0)
	_pad_button(JOY_BUTTON_RIGHT_SHOULDER, false)
	if kirma > 12.0:
		_fail(["Top ayaktan uzaktayken yön değiştirdi: %.0f°" % kirma])
		return
	var tn: int = h.drib_touches - t0
	if lost or dmax > 2.0 or tn < 4 or tn > 16:
		_fail(["Top sürme: kayıp %s, en uzak %.2f m, dokunuş %d" % [str(lost), dmax, tn]])
		return
	print("DRIBBLE TOUCH OK: 3 sn'de %d dokunuş, en uzak %.2f m" % [tn, dmax])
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
	# Oyun planı kaydırıcıları: savunma hattı / genişlik insan takımının yerleşimini değiştirir, CPU takımını değil
	var gst = root.get_node("GameState")
	var tq = null
	for q in h.teams[h.human_team]:
		if q.role == "DEF" and absf(q.slot.y) > 10.0:
			tq = q
			break
	var cq = h.teams[1 - h.human_team][3]
	var tac_old: Dictionary = gst.tac.duplicate()
	gst.tac.hat = 0
	gst.tac.genislik = 0
	var lo: Vector3 = h.formation_pos(tq)
	var clo: Vector3 = h.formation_pos(cq)
	gst.tac.hat = 100
	gst.tac.genislik = 100
	var hi: Vector3 = h.formation_pos(tq)
	var chi: Vector3 = h.formation_pos(cq)
	gst.tac = tac_old
	var fwd: float = (hi.x - lo.x) * h.dir_of(h.human_team)
	if fwd < 3.0 or absf(hi.z) <= absf(lo.z) or clo.distance_to(chi) > 0.01:
		_fail(["Taktik kaydırıcı etkisiz: ileri %.1f m, genişlik %.1f → %.1f, CPU fark %.2f" % [fwd, absf(lo.z), absf(hi.z), clo.distance_to(chi)]])
		return
	print("TACTICS SLIDERS OK: hat +%.1f m, genişlik %.1f → %.1f m" % [fwd, absf(lo.z), absf(hi.z)])
	h.hud.halftime_show("TEST", ["A", "B"], [1, 0], h._stat_rows())
	if h.hud.half_panel == null or h._stat_rows().size() != 6:
		_fail(["Devre arası paneli yok"])
		return
	h.hud.halftime_hide()
	print("HALFTIME PANEL OK")
	var pj := InputEventJoypadButton.new(); pj.device = 3; pj.button_index = JOY_BUTTON_A; pj.pressed = true
	h.hud.pad_mode = false
	h.hud._input(pj)
	var pm1: bool = h.hud.pad_mode and not h.hud.touch_root.visible
	var tt := InputEventScreenTouch.new(); tt.index = 0; tt.position = Vector2(1500, 300); tt.pressed = true
	h.hud._input(tt)
	var tu := InputEventScreenTouch.new(); tu.index = 0; tu.position = Vector2(1500, 300); tu.pressed = false
	h.hud._input(tu)
	if not pm1 or h.hud.pad_mode:
		_fail(["Kol girişi dokunmatik tuşları gizlemiyor / dokunuş geri getirmiyor"])
		return
	print("PAD HIDES TOUCH OK")
	# 3.36 (sahip videosu: rakip topu sürenle iç içe girip öyle kalıyordu): rakibi topu sürenin tam içine koy; ayrılıp omuz omuza kalmalı
	for i in 600:
		if h.state == "play" and h.controlled != null and h.controlled.role != "GK":
			break
		await physics_frame
	var ben = h.controlled
	var icice := 0
	var bak := 0
	for tur in 3:
		h.state = "play"
		h.holder = ben
		h.last_touch = ben
		ben.position = Vector3(0, 0, -6.0 + tur * 6.0)
		h.ball.position = ben.position + ben.forward() * 0.5 + Vector3(0, 0.11, 0)
		h.ball.vel = Vector3.ZERO
		var rk = h.teams[1 - h.human_team][6 + tur]
		rk.position = ben.position + Vector3(0.12, 0, 0.08)
		rk.vel = Vector3.ZERO
		h.hud.touch_stick = Vector2(0.9, 0.2 - tur * 0.2)
		for i in 90:
			await physics_frame
			if h.state != "play":
				break
			if i > 15 and rk.anim not in ["slide", "fall"] and ben.anim not in ["slide", "fall"]:      # yerde kayan/düşen oyuncu ayrı
				bak += 1
				if h.dist2d(rk.position, ben.position) < 0.7:
					icice += 1
	h.hud.touch_stick = Vector2.ZERO
	if bak < 40 or icice > 0:
		_fail(["Rakip, oyuncunun içinde kalıyor: %d/%d kare" % [icice, bak]])
		return
	print("OMUZ OMUZA OK: %d karede iç içe girme yok" % bak)
	# 3.38 beden dili: duruşlar sağlam, el hedefe yetişiyor, oyun durunca oyuncular birbirinden farklı duruyor, oyun başlayınca bırakıyor
	var dm := PlayerModel.new()
	root.add_child(dm)
	dm.build({"skin": 1, "face": 3}, {}, 0, false)
	# 3.39 eller: ağların hepsi parmak kemiklerine bağlı, yumrukta parmak ucu avuca yaklaşıyor
	for v in 6:
		for lv in 3:
			var ba: PackedInt32Array = (load("res://assets/players/body_%d_%d.res" % [v, lv]) as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_BONES]
			for eb in range(PlayerModel.B_COUNT, PlayerModel.B_COUNT + 6):
				if not ba.has(eb):
					_fail(["El: gövde %d ayrıntı %d parmak kemiği %d kullanılmıyor" % [v, lv, eb]])
					return
	var uc := Vector3(0.10, 0.752, -0.02) - PlayerModel.global_rest(19)
	var ac0 := dm.skel.get_bone_global_pose(PlayerModel.B_HAND_L).affine_inverse() * (dm.skel.get_bone_global_pose(19) * uc)
	dm.el_sik(Vector2(1, 1))
	var ac1 := dm.skel.get_bone_global_pose(PlayerModel.B_HAND_L).affine_inverse() * (dm.skel.get_bone_global_pose(19) * uc)
	if ac1.y < ac0.y + 0.03 or ac1.length() > ac0.length() - 0.03:
		_fail(["El: yumruk kapanmıyor (%s -> %s)" % [ac0, ac1]])
		return
	print("ELLER OK: yumrukta parmak ucu %.0f mm bileğe yaklaşıyor" % ((ac0.length() - ac1.length()) * 1000.0))
	dm.yakin(true)
	for jn in range(1, 16):
		dm.jest = Vector2(jn, 1.0)
		for jt in 4:
			dm.pose("run", jt * 0.7, 0.0, 0.0, 1.0, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, 0)
			for bi in PlayerModel.B_COUNT + 6:
				var bq := dm.skel.get_bone_pose_rotation(bi)
				if not (is_finite(bq.x) and is_finite(bq.w) and bq.is_normalized()):
					_fail(["Duruş %d bozuk kemik üretiyor (%d)" % [jn, bi]])
					return
		if jn == PlayerModel.J_BELDE:
			var el := dm.skel.get_bone_global_pose(PlayerModel.B_HAND_L).origin
			if absf(el.y - 1.07) > 0.09 or absf(el.x - 0.18) > 0.09:
				_fail(["El bele yetişmiyor: %s" % el])
				return
	dm.free()
	h.state = "play"
	h._begin_restart("throw_in", 1 - h.human_team, Vector3(0, 0, h.HZ))
	h.restart_taker.touch_cd = 9.0
	for op in h.players:
		if op != h.restart_taker:
			op.position = h.formation_pos(op)
			op.anim = "run"
			op.stun = 0.0
	var duruslar := {}
	for i in 170:
		h.state = "restart"
		h.state_t = 0.0
		await physics_frame
		for op in h.players:
			if op.model.jest.y > 0.8:
				duruslar[int(op.model.jest.x)] = true
	if duruslar.size() < 4:
		_fail(["Oyun dururken duruş çeşidi az: %s" % str(duruslar.keys())])
		return
	h.state = "play"
	h.state_t = 1.0
	for i in 60:
		await physics_frame
	var kalan := 0
	for op in h.players:
		if op.model.jest.y > 0.5 and not int(op.model.jest.x) in [PlayerModel.J_ISTE_R, PlayerModel.J_ISTE_L] and h.dist2d(op.position, h.ball.position) < 38.0:
			kalan += 1
	if kalan > 0 and h.state == "play":
		_fail(["Oyun başlayınca %d oyuncu bekleme duruşunda kaldı" % kalan])
		return
	print("BEDEN DİLİ OK: 15 duruş, duran topta %d ayrı duruş" % duruslar.size())
	# A + X: tam güç baskı — rakip top sahibine koşar
	var opp = null
	for q in h.teams[1 - h.human_team]:
		if q.role == "MID":
			opp = q
			break
	# Canlı maç bir duran top / gol anında olabilir: oyun akarken ve kontrol bir saha oyuncusundayken başla
	# Duran top kendiliğinden 12 saniyede kullanılır. X'i savunma yerine
	# santra/serbest vuruş komutu olarak denememek için canlı oyun şart.
	for i in 1020:
		if h.state == "play" and h.controlled != null and h.controlled.role != "GK":
			break
		await physics_frame
	if h.state != "play" or h.controlled == null or h.controlled.role == "GK":
		_fail(["Savunma testi için top oyuna dönmedi (%s, %s)" % [h.state, h.restart_kind]])
		return
	var me = h.controlled
	h.holder = opp
	h.last_touch = opp
	h.pass_target = null
	h.buffered = ""
	h.charging = ""
	# Önceki sahneden kalan hız ve çizgi kenarı sonucu şansa bırakmasın: orta alandan, durarak başla
	me.position = Vector3(-6.0, me.position.y, clampf(me.position.z, -12.0, 12.0))
	me.vel = Vector3.ZERO
	# Prior randomized play can leave a slide animation underway; reset fixture to neutral.
	me.anim = "run"
	me.anim_t = 0.0
	me.stun = 0.0
	me.tackle_cd = 0.0
	h.slide_wait = -1.0
	opp.position = me.position + Vector3(9.0, 0, 0)
	opp.vel = Vector3.ZERO
	opp.anim = "run"
	opp.anim_t = 0.0
	opp.stun = 0.0
	h.ball.position = opp.position + Vector3(0, 0.11, 0)
	h.ball.vel = Vector3.ZERO
	h.switch_cd = 5.0
	var d0: float = h.dist2d(me.position, opp.position)
	_pad_button(JOY_BUTTON_A, true)
	_pad_button(JOY_BUTTON_X, true)
	var fp_seen := false
	for i in 40:
		await physics_frame
		h.switch_cd = 5.0
		fp_seen = fp_seen or h.full_press
	if not fp_seen:
		print("FULL PRESS debug: state %s, ctrl same %s, holder %s" % [h.state, h.controlled == me, h.holder.name if h.holder != null else "-"])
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
	# Duran top kendiliğinden 12 saniyede kullanılır. X'i savunma yerine
	# santra/serbest vuruş komutu olarak denememek için canlı oyun şart.
	for i in 1020:
		if h.state == "play" and h.controlled != null and h.controlled.role != "GK":
			break
		await physics_frame
	if h.state != "play" or h.controlled == null or h.controlled.role == "GK":
		_fail(["Savunma testi için top oyuna dönmedi (%s, %s)" % [h.state, h.restart_kind]])
		return
	var opp2 = null
	for q in h.teams[1 - h.human_team]:
		if q.role == "MID":
			opp2 = q
	var me3 = h.controlled
	me3.vel = Vector3.ZERO
	me3.position = Vector3(-4.0, me3.position.y, 0.0)
	opp2.vel = Vector3.ZERO
	me3.tackle_cd = 0.0
	me3.stun = 0.0
	me3.anim = "run"
	h.holder = opp2
	h.last_touch = opp2       # top rakipte: önceki testten kalan "bizim son dokunuş" X'i şut tamponuna almasın
	h.buffered = ""
	h.charging = ""
	opp2.position = me3.position + me3.forward() * 3.0
	opp2.stun = 0.5
	h.ball.position = opp2.position + me3.forward() * 0.45 + Vector3(0, 0.11, 0)
	h.ball.vel = Vector3.ZERO
	h.pass_target = null
	h.switch_cd = 5.0          # otomatik oyuncu değişimi testi bozmasın
	_pad_button(JOY_BUTTON_X, true)
	var slid := false
	var trace := []
	for i in 12:
		await physics_frame
		h.switch_cd = 5.0
		slid = slid or me3.anim == "slide"
		trace.append("%d:%s/%s/%s/%s/%s" % [i, me3.anim, h.holder.name if h.holder != null else "-", h.controlled == me3, h.buffered, h.charging])
	_pad_button(JOY_BUTTON_X, false)
	if not slid:
		print("SLIDE debug: state %s, ctrl same %s, cd %.2f, me3 %s %s" % [h.state, h.controlled == me3, me3.tackle_cd, me3.name, me3.role])
		print("SLIDE trace: ", " ".join(trace))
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
	# 3.27 R2 çalım: R2 çalıma bağlı (depar R1); çalımlar çeşitli; çalım anında YZ müdahalesi çoğu zaman boşa gider
	var r2_ok := false
	for ev in InputMap.action_get_events("skill"):
		if ev is InputEventJoypadMotion and ev.axis == JOY_AXIS_TRIGGER_RIGHT:
			r2_ok = true
	for ev in InputMap.action_get_events("sprint"):
		if ev is InputEventJoypadMotion and ev.axis == JOY_AXIS_TRIGGER_RIGHT:
			r2_ok = false
	if not r2_ok:
		_fail(["R2 çalıma bağlı değil ya da hâlâ depar"])
		return
	var kinds := {}
	var r2_lost := [0, 0]
	for mode in 2:
		for k in 80:
			me4.stun = 0.0
			me4.anim = "run"
			me4.skill_cd = 0.0
			me4.evade_t = 0.0
			me4.skill_dur = 0.0
			me4.vel = me4.forward() * 6.0
			opp3.stun = 0.0
			opp3.anim = "run"
			opp3.tackle_cd = 0.0
			opp3.position = me4.position + me4.forward() * 1.3
			opp3.facing = me4.facing + PI
			h.holder = me4
			if mode == 1:
				h._skill_move(me4, Vector3.ZERO)
				kinds[me4.anim] = true
				opp3.stun = 0.0
				opp3.anim = "run"
			h._try_tackle(opp3, false)
			if h.holder != me4:
				r2_lost[mode] += 1
	if kinds.size() < 4 or r2_lost[1] * 3 > r2_lost[0] + 3:
		_fail(["R2 çalım: çeşit %d, top kaybı normal %d / çalımda %d" % [kinds.size(), r2_lost[0], r2_lost[1]]])
		return
	print("R2 SKILL OK: %d çeşit (%s), YZ müdahalesiyle top kaybı %d/80 → çalımda %d/80" % [kinds.size(), ",".join(kinds.keys()), r2_lost[0], r2_lost[1]])
	# 3.31: bütün çalımların top yolu oyuncunun ayağının dibinde başlar ve biter (kopmaz), duruşları hatasız çizilir
	for mvn in Footballer.SKILL_ANIMS:
		var b0: Vector3 = h._skill_ball(mvn, 0.0)
		var b1: Vector3 = h._skill_ball(mvn, 1.0)
		var jump := 0.0
		var lastb := b0
		for i in 41:
			var bb: Vector3 = h._skill_ball(mvn, i / 40.0)
			jump = maxf(jump, bb.distance_to(lastb))
			lastb = bb
		if Vector2(b0.x, b0.z).length() > 0.75 or Vector2(b1.x, b1.z).length() > 1.4 or b1.y > 0.35 or jump > 0.5 or PlayerModel.anim_length(mvn) <= 0.0:
			_fail(["çalım top yolu: %s baş %s son %s sıçrama %.2f" % [mvn, b0, b1, jump]])
			return
	print("SKILL PATHS OK: %d hareket" % Footballer.SKILL_ANIMS.size())
	# 3.31 titreşim: golde desen başlar; ayar kapalıyken hiç titremez
	var gsv = root.get_node("GameState")
	var vib0: bool = gsv.vibration
	gsv.vibration = true
	gsv.buzz_log.clear()
	gsv.buzz("goal")
	var on_n: int = gsv.buzz_log.size()
	gsv.vibration = false
	gsv.buzz_log.clear()
	gsv.buzz("goal")
	var off_n: int = gsv.buzz_log.size()
	gsv.vibration = vib0
	var ep := FileAccess.get_file_as_string("res://export_presets.cfg")
	if on_n < 1 or off_n != 0 or (ep != "" and ep.count("permissions/vibrate=true") < 2):
		_fail(["titreşim: açık %d, kapalı %d atım" % [on_n, off_n]])
		return
	print("VIBRATION OK: açıkken titrer, kapalıyken titremez")
	# 3.31 forma arkası: aynı oyuncu aynı hücreyi alır, Türkçe büyük harf doğru
	if PlayerModel.shirt_name("Emre Işık") != "IŞIK" or PlayerModel.shirt_name("Ali Çiçek") != "ÇİÇEK":
		_fail(["forma adı: %s" % PlayerModel.shirt_name("Ali Çiçek")])
		return
	print("SHIRT NAME OK")
	# 3.33 top: her sekme bir öncekinden alçak, sonunda yere oturur ve öyle kalır; ıslakta daha az seker; tahmin gerçek yolla aynı
	var son_tepe := []
	for islak in 2:
		var wet0: bool = Ball.wet
		Ball.wet = islak == 1
		var tb := Ball.new()
		root.add_child(tb)
		tb.position = Vector3(0, Ball.R, 0)
		tb.vel = Vector3(10, 8, 0)
		tb.spin = Vector3(0, 9, 0)
		var tah := tb.predict_path(3.0, 1.0 / 60.0)
		var tepeler := []
		var ust := 0.0
		var alt := 9.0
		var sap := 0.0
		for i in 600:
			tb.step(1.0 / 60.0)
			if i < 178:
				sap = maxf(sap, tb.position.distance_to(tah[i + 1]))
			var a: float = tb.position.y + tb.mesh.position.y - Ball.R * tb.mesh.scale.x
			alt = minf(alt, a)
			if tb.bounced > 0.0:
				tepeler.append(ust)
				ust = 0.0
				tb.bounced = 0.0
			ust = maxf(ust, a)
			if i > 420 and absf(a) > 0.012:
				_fail(["Duran top yerde değil: %.3f m" % a])
				return
		for i in range(1, tepeler.size()):
			if tepeler[i] >= tepeler[i - 1]:
				_fail(["Sekme alçalmıyor: %s" % [tepeler]])
				return
		if tepeler.size() < 3 or alt < -0.012 or sap > 0.4 or absf(tb.position.z) < 0.5:
			_fail(["Top fiziği: sekme %s, en alt %.3f, tahmin farkı %.2f, falso %.2f m" % [tepeler, alt, sap, tb.position.z]])
			return
		son_tepe.append(tepeler[1])
		Ball.wet = wet0
		tb.queue_free()
	if son_tepe[1] >= son_tepe[0]:
		_fail(["Islak zeminde top daha çok sekiyor: %s" % [son_tepe]])
		return
	# havadan alınan top: görüntü ayağa düşer, yerde söner
	var hb := Ball.new()
	root.add_child(hb)
	hb.position = Vector3(0, Ball.R, 0)
	hb.indir(1.2, 0.0)
	for i in 120:
		hb.roll_visual(1.0 / 60.0)
	if hb.hop > 0.001:
		_fail(["Kontrol edilen top yere inmedi (%.2f)" % hb.hop])
		return
	hb.queue_free()
	# 3.36: dışarı çıkan yer topu panodan döner, stadın dışına gitmez
	var kb := Ball.new()
	root.add_child(kb)
	kb.position = Vector3(50, Ball.R, 5)
	kb.vel = Vector3(22, 0, 6)
	var kx := 0.0
	for i in 400:
		kb.step(1.0 / 60.0)
		kx = maxf(kx, kb.position.x)
	if kx > 57.3 or kb.position.x > 57.0:
		_fail(["Top panodan dönmüyor: en uzak %.1f, son %.1f" % [kx, kb.position.x]])
		return
	kb.queue_free()
	print("TOP YERDE OK: ikinci sekme kuru %.2f m, ıslak %.2f m" % [son_tepe[0], son_tepe[1]])
	# 3.33 ıslak zemin damlaları
	var su := Islak.new()
	root.add_child(su)
	su.kur(1)
	su.sic(Vector3.ZERO, Vector3(5, 0, 0), 10, 2.0)
	su.halka(Vector3.ZERO, 0.4)
	su.ilerle(0.1)
	if su.toplam < 12:
		_fail(["Su sıçraması çıkmadı (%d)" % su.toplam])
		return
	su.queue_free()
	print("SU OK")
	# 3.33 akıcılık yöneticisi: yavaş karede çözünürlük iner, en sonda özellik kapanır; bol pay varken geri çıkar; kalite adı değişmez
	var hz := Hiz.new()
	gsv.add_child(hz)
	hz.vp = root
	hz._bekle = 0.0
	var q0: int = gsv.quality
	var kare := 0
	while hz.ozellik < 2 and kare < 3000:
		hz.ayarla(0.034, 30.0)
		kare += 1
	var inen: int = hz.adim
	for i in 2400:
		hz.ayarla(0.0166, 5.0)
	if inen < 3 or hz.adim != 0 or gsv.quality != q0 or kare > 400:
		_fail(["Akıcılık ayarı: %d basamak indi, sonra %d, %d karede" % [inen, hz.adim, kare]])
		return
	hz.queue_free()
	print("HIZ AYARI OK: %.1f sn'de %d basamak indi, rahatlayınca geri çıktı" % [kare * 0.034, inen])
	me4.evade_t = 0.0
	me4.skill_dur = 0.0
	me4.anim = "run"
	h.holder = opp3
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
	hud.pad_mode = false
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
	# Analog tabanı parmağı izler: sağa çok çekip hemen sola dönünce analog anında sola dönmeli
	var c0 := Vector2(vp.x * 0.2, vp.y * 0.75)
	_touch(0, c0, true)
	_drag(0, c0 + Vector2(300, 0))
	var right_v: Vector2 = hud.touch_stick
	_drag(0, c0 + Vector2(100, 0))
	var left_v: Vector2 = hud.touch_stick
	_drag(0, c0 + Vector2(187, 0))
	var small_v: Vector2 = hud.touch_stick
	_touch(0, c0 + Vector2(187, 0), false)
	if right_v.x < 0.99 or left_v.x > -0.6 or small_v.length() > 0.001:
		_fail(["Analog tabanı parmağı izlemiyor: sağ %.2f, geri dönüş %.2f, ölü bölge %.2f" % [right_v.x, left_v.x, small_v.length()]])
		return
	print("STICK FOLLOW OK: sağ %.2f → geri dönüş %.2f" % [right_v.x, left_v.x])
	h.queue_free()
	await process_frame
	paused = false

	# --- Pas motoru: kısa / orta / uzun, koşana pas, ara pas (hızlı, çapraz, savunma arkası), baskı altında, YZ alıcı
	gs.demo = false
	var pm2: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(pm2)
	pm2.rng.seed = 20270101
	for i in 5:
		await physics_frame
	var ht: int = pm2.human_team
	var dd: float = pm2.dir_of(ht)
	var mates: Array = pm2.teams[ht]
	var pas_p: Footballer = mates[6]
	var rec: Footballer = mates[9]
	var foes: Array = pm2.teams[1 - ht]
	var line4 := [Vector3(dd * 14.0, 0, -15.0), Vector3(dd * 14.0, 0, -5.0), Vector3(dd * 14.0, 0, 5.0), Vector3(dd * 14.0, 0, 15.0)]
	# [ad, tür, pasör, alıcı konumu, alıcı hızı, rakipler, şarj, en az başarı / 6]
	var cases := [
		["kısa pas 8 m", "pass_ball", Vector3(0, 0, 0), Vector3(dd * 6.0, 0, 5.0), Vector3.ZERO, [], 0.2, 6],
		["orta pas 20 m", "pass_ball", Vector3(0, 0, 0), Vector3(dd * 17.0, 0, -10.0), Vector3.ZERO, [], 0.3, 6],
		["uzun pas 36 m", "pass_ball", Vector3(-dd * 12.0, 0, 0), Vector3(dd * 22.0, 0, 9.0), Vector3.ZERO, [], 0.5, 6],
		["havadan pas 30 m", "lob", Vector3(-dd * 10.0, 0, -5.0), Vector3(dd * 18.0, 0, 8.0), Vector3.ZERO, [], 0.5, 5],
		["yana koşana pas", "pass_ball", Vector3(0, 0, 0), Vector3(dd * 12.0, 0, -10.0), Vector3(0, 0, 7.0), [], 0.3, 6],
		["hızlı koşucuya ara pas", "through_ball", Vector3(-dd * 6.0, 0, 0), Vector3(dd * 6.0, 0, -6.0), Vector3(dd * 8.5, 0, 0), [], 0.4, 6],
		["çapraz koşuya ara pas", "through_ball", Vector3(-dd * 4.0, 0, 8.0), Vector3(dd * 8.0, 0, 14.0), Vector3(dd * 6.0, 0, -5.0), [], 0.4, 6],
		["savunma arkasına ara pas", "through_ball", Vector3(-dd * 6.0, 0, 0), Vector3(dd * 11.0, 0, -2.0), Vector3(dd * 8.0, 0, 0), line4, 0.5, 4],
		["koşmayana ara pas", "through_ball", Vector3(0, 0, 0), Vector3(dd * 15.0, 0, 0), Vector3.ZERO, [], 0.2, 6],
		["baskı altında pas", "pass_ball", Vector3(0, 0, 0), Vector3(dd * 14.0, 0, 8.0), Vector3.ZERO, [Vector3(1.4, 0, -0.6)], 0.3, 4],
	]
	var pfails := []
	for cs in cases:
		var okn := 0
		var tsum := 0.0
		var off_calls := 0
		var adv := 0.0
		var who := ""
		for trial in 6:
			_pass_setup(pm2, pas_p, rec, cs[2], cs[3], cs[4], cs[5])
			await physics_frame
			_pass_setup(pm2, pas_p, rec, cs[2], cs[3], cs[4], cs[5])
			pm2.charge = cs[6]
			pm2._pass_to(pas_p, rec, cs[1], cs[6])
			var r: Array = await _pass_watch(pm2, rec, 300)
			if pm2.state == "restart" and pm2.restart_kind == "free_kick":
				off_calls += 1
			if r[0]:
				okn += 1
				tsum += r[1]
				adv += pm2.rel_x(ht, r[2].x) - pm2.rel_x(ht, cs[3].x)
			else:
				who = r[3]
		var line := "PASS %s: %d/6, ort. süre %.2f s, alıcının ilerlemesi %.1f m%s" % [cs[0], okn, tsum / maxf(okn, 1), adv / maxf(okn, 1), ("" if who == "" else ", kaçan: " + who)]
		print(line)
		if okn < cs[7]:
			pfails.append(line)
		if cs[0] == "koşmayana ara pas" and okn > 0 and adv / okn > 9.0:
			pfails.append("Koşmayan oyuncuya ara pas çok uzağa gitti (%.1f m)" % (adv / okn))
		if cs[0] == "savunma arkasına ara pas" and off_calls > 1:
			pfails.append("Ara pas sık ofsayt oldu (%d)" % off_calls)
	# YZ alıcı: rakip takımın pası, YZ takım arkadaşı koşuda karşılar
	var cpu_mates: Array = foes
	var cpas: Footballer = cpu_mates[6]
	var cr: Footballer = cpu_mates[9]
	var cd: float = pm2.dir_of(1 - ht)
	var cok := 0
	for trial in 6:
		var far := []
		_pass_setup(pm2, cpas, cr, Vector3(-cd * 5.0, 0, 4.0), Vector3(cd * 10.0, 0, -6.0), Vector3(cd * 6.0, 0, 3.0), far)
		await physics_frame
		_pass_setup(pm2, cpas, cr, Vector3(-cd * 5.0, 0, 4.0), Vector3(cd * 10.0, 0, -6.0), Vector3(cd * 6.0, 0, 3.0), far)
		pm2._pass_to(cpas, cr, "through_ball", 0.4)
		var r2: Array = await _pass_watch(pm2, cr, 300)
		if r2[0]:
			cok += 1
	print("PASS YZ alıcı ara pas: %d/6" % cok)
	if cok < 4:
		pfails.append("YZ alıcı ara pası alamadı: %d/6" % cok)
	# Hedef seçimi: analog yönündeki oyuncu; analogsuz en yakına değil, pas yolu açık olana
	_pass_setup(pm2, pas_p, rec, Vector3(0, 0, 0), Vector3(dd * 14.0, 0, 9.0), Vector3.ZERO, [Vector3(dd * 6.0, 0, -4.0)])
	var other: Footballer = mates[7]
	other.position = Vector3(dd * 6.0, 0, -6.0)
	other.vel = Vector3.ZERO
	var aim_l := Vector3(dd, 0, -1.2).normalized()
	var pick_l: Dictionary = pm2._choose_pass(pas_p, aim_l, "pass_ball", true, 0.3)
	var aim_r := Vector3(dd, 0, 0.9).normalized()
	var pick_r: Dictionary = pm2._choose_pass(pas_p, aim_r, "pass_ball", true, 0.3)
	var pick_n: Dictionary = pm2._choose_pass(pas_p, Vector3(dd, 0, 0), "pass_ball", false, 0.3)
	print("PASS SEÇİM: sol analog → %s, sağ analog → %s, analogsuz → %s (yakın ama markajlı %s, açık %s)" % [pick_l.q.pname, pick_r.q.pname, pick_n.q.pname, other.pname, rec.pname])
	if pick_l.q != other or pick_r.q != rec or pick_n.q != rec:
		pfails.append("Pas hedefi seçimi yanlış")
	if not pfails.is_empty():
		_fail(pfails)
		return
	print("PASS ENGINE OK")
	# Topsuz oyun: top bizdeyken koşu, pas isteme, ofsayt çizgisi
	pm2.state = "play"
	pm2.game_time = 300.0
	for q in pm2.players:
		q.position = pm2.formation_pos(q, true)
		q.vel = Vector3.ZERO
		q.run_t = 0.0
		q.run_cd = 0.0
	var was_run := {}
	var runs := 0
	var calls := 0
	var offs := 0
	var spread := 0.0
	var nf := 0
	for fr in 900:
		if pm2.holder == null or pm2.holder.team != ht or pm2.state != "play":
			# topu insanın orta sahasına geri ver (testin amacı topsuz koşular)
			var hp: Footballer = mates[6]
			pm2.state = "play"
			pm2.holder = hp
			pm2.pass_target = null
			hp.position = Vector3(-dd * 5.0, 0, 0)
			pm2.ball.position = hp.position + Vector3(0, 0.14, 0)
			pm2._set_controlled(hp)
		await physics_frame
		var line_x: float = pm2.second_last_defender_x(1 - ht)
		for q in mates:
			if q.run_t > 0.0 and not was_run.get(q, false):
				runs += 1
			was_run[q] = q.run_t > 0.0
			if q.wants_ball:
				calls += 1
			if q != pm2.holder and q.role != "GK" and q.run_t <= 0.0 and pm2.rel_x(ht, q.position.x) > line_x + 2.5 and pm2.rel_x(ht, q.position.x) > pm2.rel_x(ht, pm2.ball.position.x):
				offs += 1
		if fr % 30 == 0:
			var near := 0.0
			for q in mates:
				if q != pm2.holder and q.role != "GK":
					near += pm2.dist2d(q.position, pm2.ball.position)
			spread += near / 9.0
			nf += 1
	print("OFFBALL: savunma arkasına koşu %d, pas isteme %d kare·oyuncu, ofsaytta bekleme %d kare·oyuncu, topa ort. uzaklık %.1f m" % [runs, calls, offs, spread / nf])
	if calls == 0:
		_fail(["Topsuz oyuncular pas istemedi"])
		return
	if offs > 900:
		_fail(["Oyuncular sık sık ofsaytta bekliyor (%d)" % offs])
		return
	print("OFFBALL OK")
	pm2.queue_free()
	# Hızlandırılmış fizik gerçek zamandan önce biter. Ses iş parçacığına kapanma süresi ver.
	await process_frame
	for tick in 10:
		OS.delay_msec(16)
		await process_frame
	print("VALIDATION PASSED")
	quit(0)
