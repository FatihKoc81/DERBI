extends SceneTree
## Invoked only by the isolated menu validation job. Actual entry scene, not a mockup.

var evidence := OS.get_environment("DERBI_MENU_EVIDENCE")
var screenshot := OS.get_environment("DERBI_MENU_CAPTURE") == "1"
var candidate := OS.get_environment("DERBI_MENU_CANDIDATE") == "1"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var gs := root.get_node("GameState")
	gs.quality = 1
	change_scene_to_file("res://scenes/MainMenu.tscn")
	for i in 20:
		await process_frame
	await create_timer(0.4).timeout
	var menu := current_scene
	if not menu or menu.cur_page != "main":
		_fail("entry screen did not open")
		return
	if screenshot:
		var frame := root.get_texture().get_image()
		if frame == null or frame.is_empty() or frame.save_png(evidence) != OK:
			_fail("real render capture failed")
			return
	print("PASS main entry ", root.get_visible_rect().size)
	if not candidate:
		quit(0)
		return
	var area := root.get_visible_rect()
	var first: Button = menu.tiles["quick"]
	if root.gui_get_focus_owner() != first:
		_fail("first focus should be Quick Match")
		return
	for k in ["quick","league","cup","pens","demo","tactics","squad","settings","exit","online"]:
		var b: Button = menu.tiles[k]
		if not area.encloses(b.get_global_rect()):
			_fail("tile outside viewport: "+k+" "+str(b.get_global_rect()))
			return
		if b.focus_mode != Control.FOCUS_ALL or b.focus_neighbor_left.is_empty() or b.focus_neighbor_right.is_empty() or b.focus_neighbor_top.is_empty() or b.focus_neighbor_bottom.is_empty():
			_fail("incomplete focus graph "+k)
			return
	var next := first.get_node(first.focus_neighbor_right) as Control
	if next != menu.tiles["league"]:
		_fail("right focus path changed")
		return
	var up := first.get_node(first.focus_neighbor_top) as Control
	if up != menu.tiles["online"]:
		_fail("online focus path missing")
		return
	var ev := InputEventAction.new()
	ev.action = "ui_right"
	ev.pressed = true
	Input.parse_input_event(ev)
	await process_frame
	ev = InputEventAction.new()
	ev.action = "ui_right"
	ev.pressed = false
	Input.parse_input_event(ev)
	await process_frame
	if root.gui_get_focus_owner() != menu.tiles["league"]:
		_fail("ui_right did not move focus")
		return
	await create_timer(0.2).timeout
	if menu.tiles["league"].scale.x < 1.025:
		_fail("focused card is not larger")
		return
	for k in ["quick","league","cup","pens","tactics","squad","settings","online"]:
		var expected: String = "teams" if k in ["quick","pens"] else str(k)
		menu.show_page("main")
		menu.tiles[k].pressed.emit()
		await process_frame
		if menu.cur_page != expected:
			_fail("destination "+k+" expected "+expected+" got "+menu.cur_page)
			return
	print("PASS all 10 controls in bounds, explicit directional focus and enlarged selected card; 8 destinations unchanged")
	quit(0)

func _fail(reason: String) -> void:
	push_error("MENU FAIL: " + reason)
	quit(1)
