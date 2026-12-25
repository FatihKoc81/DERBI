extends SceneTree
## Geliştirici aracı (dışa aktarılmaz): yayın kamerasında çizilen hafif gövdeleri üretir (body_N_1 -> body_N_2, ~2400 üçgen).
func _initialize() -> void:
	for v in 6:
		var a: ArrayMesh = load("res://assets/players/body_%d_1.res" % v)
		var out := ArrayMesh.new()
		for s in a.get_surface_count():
			var ar := a.surface_get_arrays(s)
			var n: int = (ar[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
			var st := SurfaceTool.new()
			st.create_from(a, s)
			var idx := st.generate_lod(0.04, 7200 if a.get_surface_count() == 1 else int(7200.0 * n / 21000.0))
			# kullanılmayan köşeler atılır
			var ser := {}
			var sira := PackedInt32Array()
			var ni := PackedInt32Array()
			for i in idx:
				if not ser.has(i):
					ser[i] = sira.size()
					sira.append(i)
				ni.append(ser[i])
			var vn: int = (ar[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var br := []
			br.resize(Mesh.ARRAY_MAX)
			for k in Mesh.ARRAY_MAX:
				if ar[k] == null or k == Mesh.ARRAY_INDEX:
					continue
				var w: int = ar[k].size() / vn
				var y = ar[k].duplicate()
				y.resize(sira.size() * w)
				for i in sira.size():
					for j in w:
						y[i * w + j] = ar[k][sira[i] * w + j]
				br[k] = y
			br[Mesh.ARRAY_INDEX] = ni
			var fl: int = a.surface_get_format(s) & ~((1 << Mesh.ARRAY_MAX) - 1)
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, br, [], {}, fl)
			print(v, " ", s, " üçgen ", n / 3, " -> ", ni.size() / 3, " köşe ", vn, " -> ", sira.size(), " biçim ", a.surface_get_format(s), " ", out.surface_get_format(s))
		out.custom_aabb = a.custom_aabb
		print(ResourceSaver.save(out, "res://assets/players/body_%d_2.res" % v, ResourceSaver.FLAG_COMPRESS))
	quit()
