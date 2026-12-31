extends SceneTree
# Isolated deterministic test. No real controller required; Android device testing is separate.
var errors := 0
func _initialize() -> void:
	call_deferred("_run")
func check(c: bool, title: String) -> void:
	print("PASS " if c else "FAIL ", title)
	if not c: errors += 1
func _button(action: StringName, button: int) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton and e.button_index == button: return true
	return false
func _run() -> void:
	var gs := root.get_node("GameState")
	check(gs.VERSION_CODE == 97 and gs.VERSION_NAME == "3.45.0", "version")
	check(Teams.count() == 16 and not Ligler.GERCEK and Ligler.ulkeler.size() == 1, "fictional roster only")
	gs.pad_layout = 0
	gs._setup_input()
	check(_button("pass_ball", JOY_BUTTON_A), "A pass")
	check(_button("shoot", JOY_BUTTON_X), "X shoot")
	check(_button("lob", JOY_BUTTON_B), "B cross")
	check(_button("through_ball", JOY_BUTTON_Y), "Y through")
	var valid := Competition.league_new(0)
	var keymap := Competition.anahtarlar(valid)
	check(not Competition.esle(valid.duplicate(true), keymap).is_empty(), "original club career preserved")
	var legacy := keymap.duplicate()
	legacy[0] = "UNSUPPORTED/legacy"
	check(Competition.esle(valid.duplicate(true), legacy).is_empty(), "unsupported club never remapped to an unrelated club")
	gs.quality = 0
	gs.match_kind = "friendly"
	gs.commentary_voice = false
	var m = load("res://scenes/Match.tscn").instantiate()
	root.add_child(m)
	m.set_physics_process(false)
	m.set_process(false)
	m._set_controlled(m.teams[0][6])
	check(m.teams[0][6].ring.visible, "selected player ring")
	check(m.camera != null and m.YAY_Y == 41.0, "high broadcast camera")
	for i in range(6): await process_frame
	m.queue_free()
	await process_frame
	print("DERBI97 ", errors, " failed")
	quit(1 if errors else 0)
