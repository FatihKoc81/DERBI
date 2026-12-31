extends SceneTree
# Exercise the same settings tile and update button signal used by touch/gamepad.
# No Play or install action is simulated as successful.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if change_scene_to_file("res://scenes/MainMenu.tscn") != OK:
		quit(1)
		return
	for i in 8:
		await process_frame
	var menu = current_scene
	if menu == null or not menu.tiles.has("settings"):
		quit(2)
		return
	menu.tiles["settings"].pressed.emit()
	for i in 5:
		await process_frame
	var button: Button = menu.update_btn
	if menu.cur_page != "settings" or not button.is_visible_in_tree() or button.disabled or button.text != "↓ DERBİ GÜNCELLE":
		quit(3)
		return
	var area := root.get_visible_rect()
	if not area.encloses(button.get_global_rect()):
		print("FAIL: update button clipped ", button.get_global_rect(), " viewport ", area)
		quit(4)
		return
	var updater: Updater = menu.updater
	button.pressed.emit()
	# Stop the genuine network request immediately and provide a controlled offline test fixture.
	if not updater.is_open() or updater.state not in ["checking", "info"]:
		quit(5)
		return
	updater._http.cancel_request()
	updater.state = "checking"
	var fixture := {"tag_name": Updater.RELEASE_TAG, "body": "versionCode=89", "assets": []}
	updater._on_releases(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), JSON.stringify([fixture]).to_utf8_buffer())
	if updater.state != "info" or not updater._msg.text.contains("En güncel sürümü"):
		quit(6)
		return
	updater.close()
	await process_frame
	if updater._panel.visible or not button.has_focus():
		quit(7)
		return
	print("UPDATE SETTINGS UI PASS: actual settings tile, visible button, one-click modal, controlled current-version and focus return; exact Play Store route fixture")
	quit(0)
