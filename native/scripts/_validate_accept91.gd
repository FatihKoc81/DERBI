extends SceneTree
var errors := 0
func _initialize() -> void:
	call_deferred("_run")
func check(cond: bool, label: String) -> void:
	if not cond:
		errors += 1
		printerr("FAIL: ",label)
func key(logical: Key, physical: Key, down: bool, repeated := false) -> void:
	var e := InputEventKey.new()
	e.keycode = logical
	e.physical_keycode = physical
	e.pressed = down
	e.echo = repeated
	Input.parse_input_event(e)
func frames() -> void:
	await process_frame
	await process_frame
	await process_frame
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.quality = 0
	gs.local_two = false
	gs.commentary_voice = false
	change_scene_to_file("res://scenes/MainMenu.tscn")
	await frames()
	var menu := current_scene
	var focused := menu.get_viewport().gui_get_focus_owner()
	if focused: focused.release_focus()
	key(KEY_ENTER, KEY_NONE, true)
	key(KEY_ENTER, 0, true, true)
	key(KEY_ENTER, 0, false)
	await frames()
	check(menu.cur_page == "teams", "logical Android Enter with missing focus advances exactly once")
	key(KEY_NONE, KEY_ENTER, true)
	key(0, KEY_ENTER, false)
	await frames()
	check(menu.cur_page == "forma", "physical Enter advances next page")
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_A
	b.pressed = true
	Input.parse_input_event(b)
	b = InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_A
	b.pressed = false
	Input.parse_input_event(b)
	await frames()
	check(menu.cur_page == "plan", "gamepad A advances once")
	if errors == 0: print("MENU ACCEPT 91 OK")
	quit(1 if errors else 0)
