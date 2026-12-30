extends SceneTree
## Actual separate Godot processes, real WebSocket relay, exact online menu buttons and football engine.
var dir := OS.get_environment("DERBI_ONLINE_TEST_DIR")
var role := OS.get_environment("DERBI_ONLINE_TEST_ROLE")
var net: Node
var gs: Node
var failed := false

func _initialize() -> void:
	call_deferred("_run")

func check(v: bool, text: String) -> bool:
	print(("PASS " if v else "FAIL ") + role + ": " + text)
	if not v: failed = true
	return v

func mark(name: String, text := "1") -> void:
	var f := FileAccess.open(dir.path_join(name), FileAccess.WRITE)
	f.store_string(text)

func wait_until(p: Callable, secs: float) -> bool:
	var start := Time.get_ticks_msec()
	while not p.call() and Time.get_ticks_msec() - start < secs * 1000.0:
		await process_frame
	return bool(p.call())

func _run() -> void:
	net = root.get_node("OnlineSession")
	gs = root.get_node("GameState")
	var before := [gs.home_team, gs.away_team, gs.duration_idx, gs.quality]
	change_scene_to_file("res://scenes/MainMenu.tscn")
	await process_frame
	await process_frame
	var menu: Node = current_scene
	var b: Button = menu.pages["main"].get_node("online_button")
	b.pressed.emit()
	await process_frame
	if not check(menu.cur_page == "online", "real Online menu opens"): quit(1); return
	var room_panel: Node = menu.pages["online"]
	if role == "host":
		room_panel.find_child("create_room", true, false).pressed.emit()
		if not check(await wait_until(func(): return net.connected, 25), "actual host transport joined"): quit(1); return
		mark("room-code", net.code)
	else:
		if not check(await wait_until(func(): return FileAccess.file_exists(dir.path_join("room-code")), 30), "shared private room code received"): quit(1); return
		menu.online_code.text = FileAccess.get_file_as_string(dir.path_join("room-code"))
		room_panel.find_child("join_room", true, false).pressed.emit()
		if not check(await wait_until(func(): return net.connected, 25), "actual guest transport joined"): quit(1); return
	if not check(await wait_until(func(): return net.paired and net.ping_ms >= 0, 20), "two real seats and ping"): quit(1); return
	check(net.ping_ms < 1000, "actual local relay RTT %d ms" % net.ping_ms)
	if role == "host":
		menu.online_home.select(0)
		menu.online_away.select(1)
		menu.online_start.pressed.emit()
	if not check(await wait_until(func(): return current_scene != menu and is_instance_valid(current_scene) and current_scene.has_method("_online_tick"), 30), "both entered actual Match scene"): quit(1); return
	await process_frame
	var m: Node = current_scene
	check(m.online and m.local_two and net.seat == (0 if role == "host" else 1), "proper online authority and local seat")
	if role == "host":
		m.skip_intro()
		await create_timer(1.0).timeout
		Input.action_press("pass_ball")
		await create_timer(0.25).timeout
		Input.action_release("pass_ball")
	else:
		if not check(await wait_until(func(): return not net.last_snapshot.is_empty(), 35), "real host snapshot received"): quit(1); return
	if not check(await wait_until(func(): return m.state == "play", 35), "kickoff entered real play under host authority"): quit(1); return
	mark(role + "-play")
	if not check(await wait_until(func(): return FileAccess.file_exists(dir.path_join("host-play")) and FileAccess.file_exists(dir.path_join("guest-play")), 20), "both real matches live"): quit(1); return
	if role == "guest":
		Input.action_press("move_right")
		Input.action_press("sprint")
		await create_timer(2.0).timeout
		Input.action_release("move_right")
		Input.action_release("sprint")
		mark("guest-input")
		if not check(await wait_until(func(): return FileAccess.file_exists(dir.path_join("host-saw-input")), 15), "host processed real guest stick and sprint"): quit(1); return
		var snap: Dictionary = net.last_snapshot
		check(int(snap.score[0]) == int(m.score[0]) and absf(float(snap.clock) - m.game_time) < 4.0, "guest uses host score and clock")
		mark("disconnecting")
		net.ws.close(1001, "fixture network loss")
		if not check(await wait_until(func(): return not net.connected, 10), "guest disconnected, no bot"): quit(1); return
		if not check(await wait_until(func(): return net.connected and net.paired, 20), "same guest credential reconnects"): quit(1); return
		check(await wait_until(func(): return net.last_snapshot.has("clock"), 10), "guest restored canonical snapshot")
		mark("guest-rejoined")
		await wait_until(func(): return FileAccess.file_exists(dir.path_join("host-finished")), 20)
	else:
		if not check(await wait_until(func(): return net.remote_stick.x > 0.6 and net.remote_action("sprint"), 15), "remote guest input reaches authoritative football seat"): quit(1); return
		var player: Footballer = m.seat_player(1)
		check(player != null, "remote team has actual controlled footballer")
		var old := player.position if player else Vector3.ZERO
		await create_timer(1.0).timeout
		check(player != null and player.position.distance_to(old) > 0.2, "remote player's actual world movement")
		mark("host-saw-input")
		if not check(await wait_until(func(): return FileAccess.file_exists(dir.path_join("disconnecting")) and not net.paired, 20), "host recognizes true guest transport loss"): quit(1); return
		var clock: float = m.game_time
		await create_timer(0.6).timeout
		check(absf(m.game_time - clock) < 0.001, "authority freezes match when opponent gone")
		if not check(await wait_until(func(): return net.paired and FileAccess.file_exists(dir.path_join("guest-rejoined")), 25), "same guest resumed match"): quit(1); return
		check(await wait_until(func(): return m.game_time > clock, 8), "match resumes without reset")
		mark("host-finished")
	await create_timer(0.5).timeout
	m.quit_to_menu()
	await process_frame
	await process_frame
	check([gs.home_team, gs.away_team, gs.duration_idx, gs.quality] == before, "local settings unchanged")
	check(not net.active, "left room, local modes independent")
	print("DERBI ONLINE " + role.to_upper() + (" FAIL" if failed else " PASS"))
	quit(1 if failed else 0)
