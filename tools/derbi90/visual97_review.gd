extends SceneTree
# Run against baseline and candidate with same seed, match fixture and camera.
# All captures occur on SceneTree main thread, no render-thread callbacks.
var directory := ""
var errors := 0
func _initialize() -> void:
	call_deferred("_run")
func _capture(label: String) -> void:
	for i in 5: await process_frame
	var image := root.get_texture().get_image()
	if image == null or image.is_empty():
		print("FAIL capture empty ", label)
		errors += 1
		return
	var e := image.save_png(directory + "/" + label + ".png")
	if e != OK: errors += 1
	print("CAPTURE ", label, " ", image.get_size(), " result=", e)
func _run() -> void:
	directory = OS.get_environment("SHOT_DIR")
	var gs = root.get_node("GameState")
	gs.demo = false
	gs.commentary_voice = false
	gs.human_side = 0
	gs.quality = int(OS.get_environment("Q"))
	gs.auto_quality = false
	gs.match_kind = "friendly"
	gs.time_of_day = 0
	gs.weather = 0
	gs.camera_mode = 0
	seed(234)
	var m = load("res://scenes/Match.tscn").instantiate()
	root.add_child(m)
	m.rng.seed = 11
	for i in 6: await process_frame
	m.skip_intro()
	for i in 30: await physics_frame
	m.hud.touch_root.visible = false
	m.hud._dokun_t = 0.0
	await _capture("kickoff")
	m.state = "play"
	m.state_t = 1.0
	m.game_time = 1245.0
	m.hud.banner_t = 0.01
	m.hud.say_t = 0.01
	m.commentary_cd = 0.0
	var p = m.teams[0][6]
	m.ball.position = p.position + Vector3(0.4, 0.14, 0)
	# Deterministically complete a real pass to the receiver; same production event path.
	m.holder = null
	m.last_touch = m.teams[0][5]
	m.pass_target = p
	m._gain(p)
	m._set_controlled(p)
	await _capture("pass-callout")
	Input.action_press("move_right")
	for i in 22: await physics_frame
	Input.action_release("move_right")
	Input.action_press("pass_ball")
	for i in 6: await physics_frame
	Input.action_release("pass_ball")
	# Wait for the portrait cache only in candidate MED/HIGH, preserving actual gameplay frame.
	m.set_physics_process(false)
	m.set_process(false)
	for i in 10: await process_frame
	await _capture("play")
	if m.hud.get("_portrait_cache") is Dictionary and int(gs.quality) > 0:
		print("PORTRAIT_CACHE ", m.hud.get("_portrait_cache").size())
		if m.hud.get("_portrait_cache").is_empty(): errors += 1
	# Actual in-engine camera diagnostic near field staff & the lower seating rows, not a mocked scene.
	m.hud.visible = false
	m.camera.near = 0.08
	m.camera.position = Vector3(5, 2.5, -34)
	m.camera.look_at(Vector3(9, 2.0, -45))
	m.camera.fov = 55.0
	await _capture("near-tribune")
	m.hud.visible = true
	m.set_physics_process(true)
	m.set_process(true)
	m.camera.fov = 20.0
	for i in 6: await physics_frame
	Engine.max_fps = 0
	var start := Time.get_ticks_usec()
	var n := 0
	var draw_sum := 0
	var prim_sum := 0
	var rid := root.get_viewport_rid()
	while Time.get_ticks_usec() - start < 5000000 and n < 600:
		await process_frame
		n += 1
		draw_sum += RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		prim_sum += RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	var elapsed := (Time.get_ticks_usec() - start) / 1000000.0
	print("METRICS Q=", gs.quality, " render_frames=", n, " seconds=", elapsed, " fps=", n/elapsed, " draw_calls=", float(draw_sum)/maxi(n,1), " primitives=", float(prim_sum)/maxi(n,1))
	quit(1 if errors else 0)
