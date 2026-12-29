extends SceneTree

func _initialize():
	call_deferred("_run")

func _run():
	var model := PlayerModel.new()
	root.add_child(model)
	model.build({"hair_style": 0, "hair_color": 1, "skin": 0}, {"shirt": Color.RED, "shirt2": Color.WHITE, "pattern": 0, "trim": Color.WHITE, "shorts": Color.WHITE, "socks": Color.RED}, 1, false)
	var sk: Skeleton3D = model.skel
	var errors := 0
	for angle in [0.0, 14.0, -14.0]:
		for speed in [4.0, 6.0, 8.0]:
			var heading := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(angle)) * -1.0
			var vel: Vector3 = heading * speed
			var frames := []
			var floor_y := 1.0
			for i in 480:
				var ph: float = (i+1)*(4.6 + 0.75*speed) / 240.0
				model.pose("run", 0.0, ph, speed, 1.0, Vector2.ZERO, Vector2(vel.x,vel.z), Vector2.ZERO, 0)
				var feet := []
				for bone in [PlayerModel.B_FOOT_L, PlayerModel.B_FOOT_R]:
					var pos: Vector3 = sk.global_transform * sk.get_bone_global_pose(bone).origin
					feet.append(pos)
					floor_y = minf(floor_y,pos.y)
				frames.append(feet)
			var count := 0
			var slide := 0.0
			var peak := 0.0
			var sides := 0.0
			for i in range(1,frames.size()):
				for leg in 2:
					var pos: Vector3 = frames[i][leg]
					if pos.y < floor_y + 0.02:
						var drift: Vector3 = (pos - (frames[i-1][leg] as Vector3))*240.0 + vel
						var speed2 := Vector2(drift.x,drift.z).length()
						peak = maxf(peak,speed2)
						slide += speed2
						sides += absf(drift.x)
						count += 1
			slide /= maxf(1,count)
			print("STRIDE %.0f° %.0f m/s n=%d floor=%.3f drift=%.3f side=%.3f max=%.2f" % [angle,speed,count,floor_y,slide,sides/maxf(1,count),peak])
			if count < 60 or not is_finite(slide) or slide > 1.2:
				errors += 1
	model.queue_free()
	await process_frame
	print("STRIDE TEST ",errors," failed")
	quit(1 if errors else 0)
