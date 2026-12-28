extends SceneTree
# Real menu render and GUI input, with before/after captures of the same exact art.
var errors: Array[String] = []
func _initialize() -> void:
	call_deferred("_run")

func ok(cond: bool, title: String) -> void:
	if cond:
		print("PASS: ", title)
	else:
		errors.append(title)
		printerr("FAIL: ", title)

func frames(n: int = 5) -> void:
	for i in n:
		await process_frame
		await RenderingServer.frame_post_draw

func shot(name: String) -> void:
	await frames()
	var path := OS.get_environment("SHOT_DIR").path_join(name + ".png")
	var img := root.get_texture().get_image()
	ok(img != null and not img.is_empty() and img.save_png(path) == OK, "rendered screenshot " + name)

func click(pos: Vector2) -> void:
	var down := InputEventMouseButton.new()
	down.position = pos
	down.global_position = pos
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	root.push_input(down, true)
	var up := InputEventMouseButton.new()
	up.position = pos
	up.global_position = pos
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	root.push_input(up, true)

func _run() -> void:
	var gs: Node = root.get_node("GameState")
	gs.demo = true
	gs.league = {}
	gs.cup = {}
	gs.home_team = Ligler.bul("TR/Galatasaray")
	ok(gs.home_team >= 0 and Teams.ad_buyuk(gs.home_team).contains("GALATASARAY"), "real selected club is Galatasaray")
	change_scene_to_file("res://scenes/MainMenu.tscn")
	await frames()
	var menu: Node = current_scene
	ok(menu.cur_page == "main" and menu.home_bg.visible and menu.home_info.visible, "actual entry is home")
	ok(menu.home_bg.material is ShaderMaterial and menu.home_bg.material.shader != null, "actual home art uses clean-header shader")
	ok(not menu.chips.visible and menu.home_info.mouse_filter == Control.MOUSE_FILTER_IGNORE, "no home stats widgets or top interactions")
	var art: Rect2 = menu.home_bg.get_global_rect()
	var vis: Vector2 = root.get_visible_rect().size
	var meta := {"x": art.position.x, "y": art.position.y, "w": art.size.x, "h": art.size.y, "logical_w": vis.x, "logical_h": vis.y}
	var f := FileAccess.open(OS.get_environment("SHOT_DIR").path_join("geometry.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(meta))
	f.close()
	var mat: Material = menu.home_bg.material
	menu.home_bg.material = null
	await shot("baseline")
	menu.home_bg.material = mat
	await shot("clean")
	# Verify a different live selected club redraws the header and nothing else changes.
	gs.home_team = Ligler.bul("TR/Fenerbahçe")
	ok(gs.home_team >= 0, "second real selected club exists")
	menu.home_info.queue_redraw()
	await shot("selected_other")
	# Top area should be completely inert. All nine existing home controls and their layout remain.
	var sc: float = art.size.x / menu.HOME_W
	click(art.position + Vector2(1250, 48) * sc)
	await frames(2)
	ok(menu.cur_page == "main", "tap on former top record chip is inert")
	click(art.position + Vector2(201, 56) * sc)
	await frames(2)
	ok(menu.cur_page == "main", "team badge/name is informational only")
	ok(menu.tiles.size() == 9, "all nine original main controls still exist")
	for k in menu.HOME_RECTS:
		var btn: Button = menu.tiles[k]
		var rr: Rect2 = btn.get_global_rect()
		ok(btn.is_visible_in_tree() and not btn.disabled and btn.focus_mode == Control.FOCUS_ALL and rr.position.y >= art.position.y + 420.0 * sc and rr.end.y <= art.end.y, "original control visible and focusable: " + k)
		for n in [btn.focus_neighbor_left, btn.focus_neighbor_right, btn.focus_neighbor_top, btn.focus_neighbor_bottom]:
			ok(menu.tiles.values().has(btn.get_node(n)), "focus remains in controls: " + k)
	# Actual pointer event on the lower Ayarlar control goes to settings.
	var settings: Button = menu.tiles["settings"]
	click(settings.get_global_rect().get_center())
	await frames(3)
	ok(menu.cur_page == "settings" and menu.pages["settings"].visible, "actual lower settings pointer press navigates")
	menu.show_page("main")
	await frames(3)
	var quick: Button = menu.tiles["quick"]
	quick.grab_focus()
	ok(root.gui_get_focus_owner() == quick, "real home control focus")
	var next: Control = quick.find_valid_focus_neighbor(SIDE_RIGHT)
	ok(next == menu.tiles["league"], "gamepad focus skips removed top row")
	ok(gs.quality == 0, "fresh Low graphics from Test84 remains")
	if errors.is_empty():
		print("DERBI HOME CLEAN VALIDATION OK")
		quit(0)
	else:
		quit(1)
