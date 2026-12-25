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
