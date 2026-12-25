extends SceneTree
## Geliştirici aracı: takım değiştirme, dokunarak ve kolla (hızlı maç yolu + SANTRA ekranı)
func _initialize() -> void:
	call_deferred("_run")
func _bas(b: Control) -> void:
	var r := b.get_global_transform_with_canvas() * (b.size * 0.5)
	var xf := root.get_screen_transform()
	for p in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = xf * r
		e.pressed = p
		Input.parse_input_event(e)
		for i in 3: await process_frame
func _pad(k: int) -> void:
	for p in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = k
		e.pressed = p
		e.device = 0
		Input.parse_input_event(e)
		for i in 3: await process_frame
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.home_team = 0
	gs.away_team = 1
	var menu: Node = (load("res://scenes/MainMenu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	for i in 5: await process_frame
	print("pencere ", root.size, " görünür ", root.get_viewport().get_visible_rect())
	menu.show_page("teams")
	for i in 5: await process_frame
	for c in [["ev", menu.home_card], ["dep", menu.away_card]]:
		for a in ["prev", "next", "next"]:
			await _bas(c[1][a])
			print("dokun ", c[0], " ", a, " -> ", gs.home_team, " ", gs.away_team, " sayfa ", menu.cur_page, " odak ", root.gui_get_focus_owner().text if root.gui_get_focus_owner() else "-")
	menu.show_page("plan")
	for i in 5: await process_frame
	await _bas(menu.pages["plan"].get_meta("m0"))
	print("TAKIMLAR dokun -> ", menu.cur_page)
	menu.show_page("plan")
	for i in 5: await process_frame
	for k in [11, 11, 11, 0]:
		await _pad(k)
		print("kol ", k, " odak ", root.gui_get_focus_owner().text, " sayfa ", menu.cur_page)
	for k in [11, 11, 0, 11, 0, 11, 0, 13, 0, 11, 0, 14, 0, 14, 0, 14, 0]:
		await _pad(k)
		print("kol ", k, " odak ", root.gui_get_focus_owner().text, " takımlar ", gs.home_team, " ", gs.away_team, " sayfa ", menu.cur_page)
	quit(0)
