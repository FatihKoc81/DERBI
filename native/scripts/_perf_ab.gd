extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): sahnenin hangi parçası ne kadar kare süresi yiyor? Parçaları tek tek gizleyip ölçer (Mobile/Vulkan).
## SAHNE=mac|toren, Q, TOD
var m: Node
func _initialize() -> void:
	call_deferred("_run")
func _e(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d
func _olc(n: int) -> float:
	for i in 3:
		await process_frame
	var a := []
	var p := Time.get_ticks_usec()
	for i in n:
		await process_frame
		var t := Time.get_ticks_usec()
		a.append((t - p) / 1000.0)
		p = t
	a.sort()
	return a[a.size() / 2]
func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = true
	gs.quality = int(_e("Q", "2"))
	gs.time_of_day = int(_e("TOD", "2"))
	m = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	m.rng.seed = 5
	for i in 5:
		await process_frame
	if _e("SAHNE", "mac") == "mac":
		m.skip_intro()
		for i in 60:
			await physics_frame
	else:
		m.state_t = 4.6
		for i in 4:
			await physics_frame
	m.set_physics_process(false)
	m.set_process(false)
	var vp := root.get_viewport()
	var rid := vp.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var N := int(_e("N", "15"))
	var say := func(ad: String, t: float) -> void:
		print("%-14s %7.1f ms  çizim %d+%d üçgen %d" % [ad, t, RenderingServer.viewport_get_render_info(rid, 0, 2), RenderingServer.viewport_get_render_info(rid, 1, 2), RenderingServer.viewport_get_render_info(rid, 0, 1)])
	if _e("OLCEK", "") != "":      # eski/yeni karşılaştırmasında çözünürlük ve özellik düzeyi eşit olsun
		vp.scaling_3d_scale = float(_e("OLCEK", "1"))
	print("hepsi-ölçek ", vp.scaling_3d_scale, " boy ", vp.size)
	for i in int(_e("ISIN", "45")):      # gölgelendiriciler arka planda derlenirken ölçme
		await process_frame
	var taban: float = await _olc(N)
	say.call("hepsi", taban)
	print("ölçek ", vp.scaling_3d_scale)
	if _e("YALNIZ", "") == "1":
		quit(0)
		return
	var g := {"zemin": [], "seyirci": [], "tribun": [], "kart_saç": [], "kabuk": [], "yüz": [], "yakın_gövde": [], "uzak_gövde": [], "pano": [], "yazı": [], "top_vb": [], "hakem_vb": []}
	for x in m.find_children("*", "GeometryInstance3D", true, false):
		if not x.visible:
			continue
		var k := "tribun"
		var sh := ""
		if x is MeshInstance3D and x.material_override is ShaderMaterial and x.material_override.shader:
			sh = x.material_override.shader.resource_path.get_file()
		if x is MultiMeshInstance3D:
			k = "seyirci"
		elif x is Label3D:
			k = "yazı"
		elif sh == "pitch.gdshader":
			k = "zemin"
		elif sh == "player_sac.gdshader":
			k = "kabuk" if float(x.material_override.get_shader_parameter("kabuk")) > 0.0 else "kart_saç"
		elif sh == "player_face.gdshader":
			k = "yüz"
		elif sh == "player_near.gdshader":
			k = "yakın_gövde"
		elif sh == "player.gdshader":
			k = "uzak_gövde"
		elif sh == "board.gdshader":
			k = "pano"
		elif sh != "stand.gdshader" and x.get_parent() != m:
			k = "top_vb"
		g[k].append(x)
	for k in g:
		if g[k].is_empty():
			continue
		for x in g[k]:
			x.visible = false
		var t: float = await _olc(N)
		say.call("-" + k, t - taban)
		for x in g[k]:
			x.visible = true
	var env: Environment = m.stadium_st.env
	env.glow_enabled = false
	say.call("-parlama", await _olc(N) - taban)
	env.glow_enabled = true
	env.adjustment_enabled = false
	say.call("-renk ayarı", await _olc(N) - taban)
	env.adjustment_enabled = true
	env.fog_enabled = false
	say.call("-sis", await _olc(N) - taban)
	env.fog_enabled = true
	env.background_mode = Environment.BG_COLOR
	say.call("-gökyüzü", await _olc(N) - taban)
	env.background_mode = Environment.BG_SKY
	m.stadium_st.sun.shadow_enabled = false
	say.call("-gölge", await _olc(N) - taban)
	m.stadium_st.sun.shadow_enabled = true
	m.hud.visible = false
	say.call("-arayüz", await _olc(N) - taban)
	m.hud.visible = true
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	say.call("-fxaa", await _olc(N) - taban)
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	vp.scaling_3d_scale = 0.7
	say.call("ölçek 0.7", await _olc(N) - taban)
	vp.scaling_3d_scale = 0.5
	say.call("ölçek 0.5", await _olc(N) - taban)
	quit(0)
