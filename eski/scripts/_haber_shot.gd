extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): lig haberleri: boş lig, ilk hafta, sezon ortası, sezon sonu ve sütun taşması. SHOT_DIR
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = true
	print("bos ", Competition.league_news({}))
	var uz := 0
	for i in Teams.count():
		if str(Teams.get_team(i).name).length() > str(Teams.get_team(uz).name).length():
			uz = i
	var en := 0
	for t in Teams.count():      # her takımla tam sezon: hata ve uzunluk
		var lg := Competition.league_new(t)
		while not lg.done:
			var h := Competition.league_news(lg)
			assert(h.size() >= 1 and h.size() <= 4)
			for x: String in h:
				en = maxi(en, x.length())
				if x.contains("%") or x.contains("<null>"):
					print("BOZUK ", x)
			Competition.league_play_week(lg)
		assert(Competition.league_news(lg).size() >= 1)
	print("en uzun haber ", en, " en uzun ad ", Teams.get_team(uz).name)
	gs.league = Competition.league_new(uz)
	var menu: Node = (load("res://scenes/MainMenu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	for d in [0, 1, 9, 99]:
		while not gs.league.done and int(gs.league.week) < d:
			Competition.league_play_week(gs.league)
		menu.show_page("league")
		for i in 8:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/h%d.png" % d)
		print(d, " ", Competition.league_news(gs.league))
	quit(0)
