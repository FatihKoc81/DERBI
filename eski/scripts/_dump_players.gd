extends SceneTree
func _init() -> void:
	var out := OS.get_environment("OUT")
	for fn in DirAccess.get_files_at("res://assets/players"):
		if not fn.ends_with(".res"): continue
		var m: ArrayMesh = load("res://assets/players/" + fn)
		var a := m.surface_get_arrays(0)
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var f := FileAccess.open(out + "/" + fn.get_basename() + ".bin", FileAccess.WRITE)
		f.store_buffer("DPM1".to_ascii_buffer()); f.store_32(V.size()); f.store_32(I.size())
		f.store_buffer(V.to_byte_array())
		f.store_buffer((a[Mesh.ARRAY_NORMAL] as PackedVector3Array).to_byte_array())
		f.store_buffer((a[Mesh.ARRAY_TEX_UV] as PackedVector2Array).to_byte_array())
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
		f.store_buffer(c.to_byte_array())
		f.store_buffer((a[Mesh.ARRAY_BONES] as PackedInt32Array).to_byte_array())
		f.store_buffer((a[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).to_byte_array())
		f.store_buffer((a[Mesh.ARRAY_CUSTOM0] as PackedFloat32Array).to_byte_array())
		f.store_buffer(I.to_byte_array())
	quit()
