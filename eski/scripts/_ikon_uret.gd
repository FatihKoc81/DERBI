extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): dokunmatik tuş figürlerini kendi oyuncu modelimizden üretir. SHOT_DIR
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var dir := OS.get_environment("SHOT_DIR")
	var vp := SubViewport.new()
	vp.size = Vector2i(640, 640)
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_back;
uniform float g = 1.0;
void fragment(){
	float d = dot(NORMAL, normalize(vec3(0.45, 0.65, 0.6)));
	float k = mix(0.62, 1.0, smoothstep(-0.25, 0.55, d));
	ALBEDO = g > 0.9 ? vec3(k * k) : vec3(k * k, 0.0, 0.0);
}
"""
	# ad: [ [poz, t, evre, hız, x, z, dönüş, saydamlık], ... ], top konumu, görüş yüksekliği, merkez y
	var L := {
		"sut": [[["shot", 0.36, 0.0, 3.0, 0.0, 0.0, 1.35, 1.0]], Vector3(0.98, 0.72, 0), 2.35, 0.95],
		"pas": [[["pass", 0.3, 0.0, 2.0, 0.3, 0.0, 1.25, 1.0], ["run", 0.0, 1.2, 5.0, -0.62, -1.0, 1.0, 0.45]], Vector3(-0.3, 0.14, 0.3), 2.3, 0.95],
		"ara": [[["run", 0.0, 1.5, 8.0, 0.4, 0.0, 1.3, 1.0], ["pass", 0.3, 0.0, 2.0, -0.75, -1.0, 1.2, 0.45]], Vector3(-0.12, 0.14, 0.3), 2.4, 0.95],
		"kosu": [[["run", 0.0, 1.45, 9.0, 0.0, 0.0, 1.35, 1.0]], null, 2.0, 0.93],
		"orta": [[["lob", 0.34, 0.0, 2.5, -0.1, 0.0, 1.3, 1.0]], Vector3(0.88, 1.42, 0), 2.35, 0.98],
		"kayma": [[["slide", 0.42, 0.0, 6.0, -0.2, 0.0, 1.3, 1.0]], Vector3(0.98, 0.2, 0), 2.45, 0.62],
		"degis": [[["run", 0.0, 0.9, 3.0, 0.0, 0.0, 0.5, 1.0]], null, 2.5, 0.95],
		"baski": [[["run", 0.0, 1.5, 7.0, 0.0, 0.0, 0.75, 1.0]], null, 2.0, 0.93],
		"kafa": [[["header", 0.24, 0.0, 1.0, 0.0, 0.0, 1.2, 1.0]], Vector3(0.42, 2.32, 0), 2.35, 1.4],
	}
	for ad in L:
		var D: Array = L[ad]
		var dug := []
		for f in D[0]:
			var m := PlayerModel.new()
			vp.add_child(m)
			m.build({"hair_style": 0, "hair_color": 0, "skin": 1, "beard": 0.0}, {"shirt": Color.WHITE, "shorts": Color.WHITE, "socks": Color.WHITE, "trim": Color.WHITE}, 0)
			m.yakin(true)
			m.pose(f[0], f[1], f[2], f[3], 1.0, Vector2.ZERO, Vector2(0, f[3]), Vector2.ZERO, 0)
			m.position = Vector3(f[4], 0, f[5])
			m.rotation.y = f[6]
			var sm := ShaderMaterial.new()
			sm.shader = sh
			sm.set_shader_parameter("g", f[7])
			for c in m.skel.get_children():
				if c is MeshInstance3D:
					c.material_override = sm
			dug.append(m)
		if D[1] != null:
			var b := MeshInstance3D.new()
			var s := SphereMesh.new()
			s.radius = 0.125
			s.height = 0.25
			b.mesh = s
			b.position = D[1]
			var bm := ShaderMaterial.new()
			bm.shader = sh
			b.material_override = bm
			vp.add_child(b)
			dug.append(b)
		cam.size = D[2]
		cam.look_at_from_position(Vector3(0, D[3] + 0.35, 6), Vector3(0, D[3], 0))
		for i in 5:
			await process_frame
		vp.get_texture().get_image().save_png(dir + "/" + ad + ".png")
		for d in dug:
			d.queue_free()
		await process_frame
	quit(0)
