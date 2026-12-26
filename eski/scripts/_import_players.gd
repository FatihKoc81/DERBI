extends SceneTree
# Geliştirici aracı: scratch'te üretilen oyuncu ağlarını (.bin) ArrayMesh .res olarak kaydeder.
# SRC=<bin klasörü> godot --headless --path . --script res://scripts/_import_players.gd

func _read(path: String) -> ArrayMesh:
	var f := FileAccess.open(path, FileAccess.READ)
	var magic := f.get_buffer(4).get_string_from_ascii()
	assert(magic in ["DPM1", "DPM2", "DPM3"])
	var n := f.get_32()
	var ni := f.get_32()
	var p := f.get_buffer(n * 12).to_float32_array()
	var nr := f.get_buffer(n * 12).to_float32_array()
	var uv := f.get_buffer(n * 8).to_float32_array()
	var col := f.get_buffer(n * 16).to_float32_array()
	var bones := f.get_buffer(n * 16).to_int32_array()
	var w := f.get_buffer(n * 16).to_float32_array()
	var rest := f.get_buffer(n * 16).to_float32_array()
	var idx := f.get_buffer(ni * 4).to_int32_array()
	var uv2 := f.get_buffer(n * 8).to_float32_array() if magic == "DPM2" else PackedFloat32Array()      # DPM2: kafa ağı, gövde derisi açılımı
	var V := PackedVector3Array(); V.resize(n)
	var N := PackedVector3Array(); N.resize(n)
	var U := PackedVector2Array(); U.resize(n)
	var C := PackedColorArray(); C.resize(n)
	for i in n:
		V[i] = Vector3(p[i * 3], p[i * 3 + 1], p[i * 3 + 2])
		N[i] = Vector3(nr[i * 3], nr[i * 3 + 1], nr[i * 3 + 2])
		U[i] = Vector2(uv[i * 2], uv[i * 2 + 1])
		C[i] = Color(col[i * 4], col[i * 4 + 1], col[i * 4 + 2], col[i * 4 + 3])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = V
	a[Mesh.ARRAY_NORMAL] = N
	a[Mesh.ARRAY_TEX_UV] = U
	if not uv2.is_empty():
		var U2 := PackedVector2Array(); U2.resize(n)
		for i in n:
			U2[i] = Vector2(uv2[i * 2], uv2[i * 2 + 1])
		a[Mesh.ARRAY_TEX_UV2] = U2
	a[Mesh.ARRAY_COLOR] = C
	if magic == "DPM3":      # saç: dinlenme konumu yerine tel yönü (iskeletle döner)
		var tg := PackedFloat32Array(); tg.resize(n * 4)
		for i in n:
			for c in 3:
				tg[i * 4 + c] = rest[i * 4 + c]
			tg[i * 4 + 3] = 1.0
		a[Mesh.ARRAY_TANGENT] = tg
	a[Mesh.ARRAY_BONES] = bones
	a[Mesh.ARRAY_WEIGHTS] = w
	a[Mesh.ARRAY_CUSTOM0] = rest
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m

func _init() -> void:
	var src := OS.get_environment("SRC")
	DirAccess.make_dir_recursive_absolute("res://assets/players")
	var d := DirAccess.open(src)
	for fn in d.get_files():
		if fn.ends_with(".bin"):
			var m := _read(src + "/" + fn)
			var out := "res://assets/players/" + fn.get_basename() + ".res"
			ResourceSaver.save(m, out, ResourceSaver.FLAG_COMPRESS)
			print(out, " ", m.get_aabb())
	quit()
