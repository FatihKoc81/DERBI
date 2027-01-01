extends SceneTree
# No live network, Play, or device signing. Test scene geometry and exact resting portrait identity.
var errors := 0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool, name: String) -> void:
	print("PASS " if ok else "FAIL ", name)
	if not ok: errors += 1
func _run() -> void:
	var gs := root.get_node("GameState")
	gs.demo = false
	gs.quality = 0
	gs.commentary_voice = false
	gs.match_kind = "friendly"
	gs.human_side = 0
	var m := (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	m.set_physics_process(false)
	m.set_process(false)
	var p: Footballer = m.teams[0][6]
	var before := p.model.skel.get_bone_pose(PlayerModel.B_HEAD)
	var sk: Skeleton3D = m.hud._portrait_mesh(p)
	check(sk != null and sk.get_bone_count() == p.model.skel.get_bone_count(), "actual fictional portrait skeleton")
	check(sk != null and sk.get_child_count() == 2 + p.model.yakin_sac.size(), "actual face/body/hair meshes")
	if sk:
		var part := sk.get_child(0) as MeshInstance3D
		check(part.mesh == p.model.near_inst.mesh and part.material_override != p.model.near_inst.material_override, "same real mesh isolated materials")
		check(p.model.skel.get_bone_pose(PlayerModel.B_HEAD).is_equal_approx(before), "live player pose remains identical")
		sk.free()
	# Trigger the real pass-completion route (no mock/comment invented).
	m.state = "play"
	m.commentary_cd = 0.0
	m.last_touch = m.teams[0][5]
	m.pass_target = p
	m.holder = null
	m._gain(p)
	check(m.hud._bubble_subject == p and m.hud.context_bubble.text == "İyi pas!", "actual pass event anchors short commentary to receiver")
	check(m.stats.completed[0] == 1 and m.holder == p, "pass outcome unchanged by callout")
	var st = m.stadium_st
	check(st.has("crowd_volume") and st.crowd_volume_count == 17, "LOW only 17 3D technical-area people")
	check(st.fans > 2000, "LOW full atlas crowd retained")
	var low := int(st.crowd_volume_count)
	m.free()
	await process_frame
	var capped: Array[int] = []
	for q in [1, 2]:
		var n := Node3D.new()
		root.add_child(n)
		var stage := Stadium.build(n, q)
		capped.append(stage.crowd_volume_count)
		check(stage.fans > 4000, "tier %d full atlas crowd" % q)
		var volume_meshes := 0
		for mm in stage.fans_mm:
			if mm.mesh is ArrayMesh:
				var arrays: Array = mm.mesh.surface_get_arrays(0)
				var triangles: int = arrays[Mesh.ARRAY_VERTEX].size() / 3
				check(triangles > 100 and triangles <= 400, "bounded 3D fan triangles " + str(triangles))
				volume_meshes += 1
		check(volume_meshes >= 3 and stage.crowd_volume_count > low and stage.crowd_volume_count <= 180, "bounded split crowd LOD %d" % q)
		n.free()
		await process_frame
	check(capped[1] > capped[0], "HIGH uses more volumes than MED")
	print("DERBI visual volume counts ", low, " / ", capped, " failures ", errors)
	quit(1 if errors else 0)
