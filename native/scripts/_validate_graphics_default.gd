extends SceneTree
# Isolated user:// under CI: real settings button, actual viewport scaling, and disk persistence.
var gs: Node
var errors: Array[String] = []
func _initialize() -> void:
	call_deferred("_run")

func ok(cond: bool, title: String) -> void:
	if cond:
		print("PASS: ", title)
	else:
		errors.append(title)
		printerr("FAIL: ", title)

func _run() -> void:
	gs = root.get_node("GameState")
	var mode := OS.get_environment("DERBI_GRAPHICS_CASE")
	ok(OS.get_environment("DERBI_MOBILE") == "1", "mobile renderer path selected")
	change_scene_to_file("res://scenes/MainMenu.tscn")
	await process_frame
	await process_frame
	var menu: Node = current_scene
	menu.tiles["settings"].pressed.emit()
	await process_frame
	var btn: Button = menu.settings_btns["kalite"]
	var probe := SubViewport.new()
	probe.size = Vector2i(1920, 1080)
	root.add_child(probe)
	await process_frame
	gs.apply_render_scale(probe)
	if mode == "fresh":
		ok(not FileAccess.file_exists(gs.CFG_PATH), "no preceding settings file")
		ok(gs.quality == 0 and btn.text == "GRAFİK: DÜŞÜK", "fresh actual Ayarlar displays Low")
		ok(is_equal_approx(probe.scaling_3d_scale, 620.0 / 1080.0), "actual low render resolution path")
		btn.pressed.emit()
		ok(gs.quality == 1 and btn.text == "GRAFİK: ORTA", "actual button raises to Medium")
		ok(is_equal_approx(probe.scaling_3d_scale, 800.0 / 1080.0), "actual medium render resolution")
		btn.pressed.emit()
		ok(gs.quality == 2 and btn.text == "GRAFİK: YÜKSEK", "actual button raises to High")
		ok(is_equal_approx(probe.scaling_3d_scale, 960.0 / 1080.0), "actual high render resolution")
		gs.difficulty = 3
		gs.save()
	elif mode == "restart":
		ok(gs.quality == 2 and btn.text == "GRAFİK: YÜKSEK", "saved High survives real process restart")
		ok(gs.difficulty == 3, "other settings preserved")
		ok(is_equal_approx(probe.scaling_3d_scale, 960.0 / 1080.0), "restart applies High render resolution")
		var cfg := ConfigFile.new()
		ok(cfg.load(gs.CFG_PATH) == OK, "saved config exists")
		ok(int(cfg.get_value("ayar", "kalite", -1)) == 2, "actual button writes High selection")
		cfg.erase_section_key("ayar", "kalite")
		ok(cfg.save(gs.CFG_PATH) == OK, "legacy partial save fixture")
	elif mode == "legacy":
		ok(FileAccess.file_exists(gs.CFG_PATH), "legacy settings still present")
		ok(gs.quality == 0 and btn.text == "GRAFİK: DÜŞÜK", "missing quality defaults Low in legacy config")
		ok(gs.difficulty == 3, "legacy unrelated preference preserved")
		ok(is_equal_approx(probe.scaling_3d_scale, 620.0 / 1080.0), "legacy fallback applies real Low")
	else:
		ok(false, "unknown test mode")
	if errors.is_empty():
		print("DERBI GRAPHICS VALIDATION OK: ", mode)
		quit(0)
	else:
		quit(1)
