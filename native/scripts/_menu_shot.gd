extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): menü sayfalarının ekran görüntüleri.
## SHOT_DIR=... xvfb-run godot --rendering-driver vulkan --path native --script res://scripts/_menu_shot.gd

func _initialize() -> void:
	call_deferred("_run")

func _snap(name: String) -> void:
	for i in 8:
		await process_frame
	var dir := OS.get_environment("SHOT_DIR")
	root.get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))

func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = true
	gs.league = Competition.league_new(2)
	for w in 6:
		Competition.league_play_week(gs.league)
	gs.cup = Competition.cup_new(2)
	Competition.cup_play_round(gs.cup, {"score": [2, 1], "pens": []})
	var menu: Node = (load("res://scenes/MainMenu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await _snap("m_main")
	if OS.get_environment("SEC") != "":        # 3.37 takım seçimi
		menu.show_page("teams")
		await _snap("s_teams")
		if OS.get_environment("SEC") == "forma":       # desen denetimi: çapraz kuşak, iki yarım, çubuklu
			for ik in [["AR/River Plate", "TR/Galatasaray"], ["FR/Monaco", "BR/Vasco da Gama"], ["TR/Fenerbahçe", "SC/Celtic"]]:
				gs.home_team = Ligler.bul(ik[0])
				gs.away_team = Ligler.bul(ik[1])
				menu.show_page("forma")
				await _snap("f_" + str(ik[0]).get_slice("/", 0))
			quit(0)
			return
		menu._sec_ac(0)
		await _snap("s_tr")
		menu._sec_ulke(1)
		await _snap("s_en")
		menu._sec_ulke(38)
		(menu.pages["sec"].get_meta("sol") as ScrollContainer).scroll_vertical = 9999
		await _snap("s_son")
		gs.league = Competition.league_new(Ligler.bul("TR/Trabzonspor"))
		for w in 8:
			Competition.league_play_week(gs.league)
		menu.show_page("league")
		await _snap("s_lig18")
		gs.league = Competition.league_new(Ligler.bul("AR/Boca Juniors"))
		for w in 8:
			Competition.league_play_week(gs.league)
		menu.show_page("league")
		await _snap("s_lig30")
		gs.cup = Competition.cup_new(Ligler.bul("HR/Hajduk Split"))
		Competition.cup_play_round(gs.cup, {"score": [2, 1], "pens": []})
		menu.show_page("cup")
		await _snap("s_kupa8")
		gs.league = {}
		menu.pick_team = Ligler.bul("ES/Real Madrid")
		menu.show_page("league")
		await _snap("s_ligsec")
		menu.squad_team = Ligler.bul("DE/Bayern Münih")
		menu.show_page("squad")
		await _snap("s_kadro")
		gs.home_team = Ligler.bul("EN/Arsenal")
		gs.away_team = Ligler.bul("IT/Inter")
		menu.show_page("plan")
		await _snap("s_plan")
		quit(0)
		return
	if OS.get_environment("KISA") != "":
		for pg in ["teams", "forma", "plan"]:
			menu.show_page(pg)
			if pg == "forma":
				for i in 6:
					await process_frame
				menu._forma_degis(0, 1)
			await _snap("m_" + pg)
		quit(0)
		return
	for pg in ["teams", "forma", "plan", "league", "cup", "tactics", "settings", "squad"]:
		menu.show_page(pg)
		await _snap("m_" + pg)
	for tb in ["taktik", "istatistik", "form"]:
		menu.plan_tab = tb
		menu.show_page("plan")
		await _snap("m_plan_" + tb)
	menu.plan_tab = "kadro"
	gs.league = {}
	gs.cup = {}
	menu.show_page("league")
	await _snap("m_league_pick")
	quit(0)
