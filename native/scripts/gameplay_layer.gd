extends "res://scripts/game.gd"

# Native Android gameplay layer. The parent script owns world construction and
# the shared player/ball arrays; this layer supplies the mobile match loop.

var shot_charge := 0.0
var shot_held := false
var ai_kick_cooldown := 0.0
var mobile_stick := Vector2.ZERO
var stick_pointer := -1
var camera_target := Vector3.ZERO
var keeper_save_cooldown := [0.0, 0.0]
var stamina_bar: ProgressBar
var shot_bar: ProgressBar

func _mat(color: Color, roughness := 0.8, metallic := 0.0) -> StandardMaterial3D:
	return material(color, roughness, metallic)

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	return box(parent, size, pos, mat)

func _build_pitch() -> void:
	# The base pitch already creates a collidable ground plane.
	super._build_pitch()

func _build_stadium() -> void:
	var stand_mat := _mat(Color(0.025,0.045,0.075),0.78)
	var seat_mesh := BoxMesh.new()
	seat_mesh.size = Vector3(0.48,0.42,0.42)
	var seat_mat := _mat(Color.WHITE,0.68)
	seat_mat.vertex_color_use_as_albedo = true
	var colors := [Color(0.10,0.18,0.30),Color(0.46,0.09,0.10),Color(0.72,0.62,0.38),Color(0.78,0.82,0.88)]
	for side in [-1,1]:
		for tier in range(13):
			var z := side*(FIELD_Z*0.5+5.0+tier*1.25)
			var y := 1.8+tier*0.78
			_box(self,Vector3(FIELD_X+18,1.05,1.6),Vector3(0,y,z),stand_mat)
		var crowd := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = seat_mesh
		mm.instance_count = 2600
		var n := 0
		for tier in range(13):
			var z := side*(FIELD_Z*0.5+5.0+tier*1.25)
			var y := 1.8+tier*0.78
			for row in range(2):
				for col in range(100):
					var x := -60.0+col*1.22
					mm.set_instance_transform(n,Transform3D(Basis.IDENTITY,Vector3(x,y+0.5,z+side*row*0.48)))
					mm.set_instance_color(n,colors[(col*7+row*3+tier)%colors.size()])
					n += 1
		crowd.multimesh = mm
		crowd.material_override = seat_mat
		add_child(crowd)
	for side in [-1,1]:
		for tier in range(12):
			_box(self,Vector3(1.5,1.0,FIELD_Z+16),Vector3(side*57,1.8+tier*0.78,0),stand_mat)
		_box(self,Vector3(FIELD_X+25,1.0,3.0),Vector3(0,14,side*48),stand_mat)
		_box(self,Vector3(FIELD_X+20,0.22,0.22),Vector3(0,12.6,side*45),_mat(Color(0.65,0.82,1.0),0.25,0.15))

func _build_goals() -> void:
	super._build_goals()
	# Recessed, visible goal nets: light grid lines behind the posts and along
	# both side panels make the goal mouth readable from the broadcast camera.
	var net_mat := _mat(Color(0.72,0.82,0.88,0.62),0.92)
	net_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for side in [-1.0,1.0]:
		var back_x := side*(FIELD_X*0.5+6.0)
		# Rear net: vertical cords across the mouth.
		for i in range(13):
			var z := -3.6+i*0.6
			_box(self,Vector3(0.055,2.35,0.045),Vector3(back_x,1.18,z),net_mat)
		# Rear net: horizontal cords.
		for i in range(1,6):
			var y := i*0.39
			_box(self,Vector3(0.055,0.045,7.25),Vector3(back_x,y,-0.0),net_mat)
		# Side panels connect the goal line to the rear net.
		for z_side in [-1.0,1.0]:
			var z := z_side*3.62
			for i in range(1,7):
				var x := side*(FIELD_X*0.5+i*0.95)
				_box(self,Vector3(0.045,2.35,0.045),Vector3(x,1.18,z),net_mat)
			for i in range(1,6):
				var y := i*0.39
				_box(self,Vector3(5.8,0.045,0.045),Vector3(side*(FIELD_X*0.5+3.0),y,z),net_mat)

func _make_player(team: int, index: int, pos: Vector3) -> CharacterBody3D:
	var p := CharacterBody3D.new()
	p.position = pos
	p.set_meta("team",team)
	p.set_meta("number",index+1)
	p.set_meta("home",pos)
	p.set_meta("stamina",1.0)
	p.set_meta("gait",randf()*TAU)
	var kit_color := Color(0.025,0.16,0.78) if team == 0 else Color(0.82,0.045,0.035)
	var kit := _mat(kit_color,0.38)
	var skin := _mat(Color(0.72,0.49,0.34),0.68)
	var torso := MeshInstance3D.new()
	var torso_mesh := CapsuleMesh.new()
	torso_mesh.radius = 0.37
	torso_mesh.height = 1.05
	torso.mesh = torso_mesh
	torso.position.y = 1.25
	torso.material_override = kit
	p.add_child(torso)
	var shirt_number := Label3D.new()
	shirt_number.text = str(index+1)
	shirt_number.font_size = 64
	shirt_number.pixel_size = 0.008
	shirt_number.outline_size = 7
	shirt_number.modulate = Color(0.98,0.98,0.94)
	shirt_number.position = Vector3(0,1.28,-0.385)
	shirt_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(shirt_number)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.24
	head_mesh.height = 0.48
	head.mesh = head_mesh
	head.position.y = 1.98
	head.material_override = skin
	p.add_child(head)
	var shorts := MeshInstance3D.new()
	var shorts_mesh := BoxMesh.new()
	shorts_mesh.size = Vector3(0.68,0.32,0.42)
	shorts.mesh = shorts_mesh
	shorts.position.y = 0.78
	shorts.material_override = _mat(Color(0.025,0.03,0.05) if team == 0 else Color(0.92,0.92,0.9))
	p.add_child(shorts)
	for side in [-1,1]:
		var leg := MeshInstance3D.new()
		leg.name = "LeftLeg" if side < 0 else "RightLeg"
		var leg_mesh := CapsuleMesh.new()
		leg_mesh.radius = 0.14
		leg_mesh.height = 0.78
		leg.mesh = leg_mesh
		leg.position = Vector3(side*0.19,0.38,0)
		leg.material_override = _mat(Color(0.9,0.9,0.86))
		p.add_child(leg)
		var arm := MeshInstance3D.new()
		arm.name = "LeftArm" if side < 0 else "RightArm"
		var arm_mesh := CapsuleMesh.new()
		arm_mesh.radius = 0.115
		arm_mesh.height = 0.76
		arm.mesh = arm_mesh
		arm.position = Vector3(side*0.45,1.28,0)
		arm.material_override = kit
		p.add_child(arm)
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	collider.shape = capsule
	collider.position.y = 0.9
	p.add_child(collider)
	var selection_ring := MeshInstance3D.new()
	selection_ring.name = "SelectionRing"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.48
	ring_mesh.outer_radius = 0.56
	selection_ring.mesh = ring_mesh
	selection_ring.rotation_degrees.x = 90.0
	selection_ring.position.y = 0.08
	selection_ring.material_override = _mat(Color(0.12,0.82,1.0),0.28,0.25)
	selection_ring.visible = false
	p.add_child(selection_ring)
	add_child(p)
	return p

func _select(p: CharacterBody3D) -> void:
	super._select(p)
	for player in home:
		var ring := player.get_node_or_null("SelectionRing") as MeshInstance3D
		if ring:
			ring.visible = player == p

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 12
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var score_panel := ColorRect.new()
	score_panel.color = Color(0.015,0.025,0.045,0.82)
	score_panel.anchor_left = 0.36
	score_panel.anchor_right = 0.64
	score_panel.anchor_top = 0.025
	score_panel.anchor_bottom = 0.105
	root.add_child(score_panel)

	score_label = Label.new()
	score_label.text = "DERBI   0  —  0"
	score_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	score_label.add_theme_font_size_override("font_size",30)
	score_panel.add_child(score_label)

	clock_label = Label.new()
	clock_label.text = "05:00"
	clock_label.anchor_left = 0.84
	clock_label.anchor_right = 0.97
	clock_label.anchor_top = 0.035
	clock_label.anchor_bottom = 0.10
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock_label.add_theme_font_size_override("font_size",28)
	root.add_child(clock_label)

	stamina_bar = ProgressBar.new()
	stamina_bar.anchor_left = 0.035
	stamina_bar.anchor_right = 0.22
	stamina_bar.anchor_top = 0.12
	stamina_bar.anchor_bottom = 0.145
	stamina_bar.min_value = 0.0
	stamina_bar.max_value = 100.0
	stamina_bar.show_percentage = false
	var stamina_bg := StyleBoxFlat.new()
	stamina_bg.bg_color = Color(0.015,0.025,0.04,0.78)
	stamina_bg.corner_radius_top_left = 7
	stamina_bg.corner_radius_top_right = 7
	stamina_bg.corner_radius_bottom_left = 7
	stamina_bg.corner_radius_bottom_right = 7
	var stamina_fill := StyleBoxFlat.new()
	stamina_fill.bg_color = Color(0.12,0.78,0.48,0.95)
	stamina_fill.corner_radius_top_left = 7
	stamina_fill.corner_radius_top_right = 7
	stamina_fill.corner_radius_bottom_left = 7
	stamina_fill.corner_radius_bottom_right = 7
	stamina_bar.add_theme_stylebox_override("background",stamina_bg)
	stamina_bar.add_theme_stylebox_override("fill",stamina_fill)
	root.add_child(stamina_bar)

	shot_bar = ProgressBar.new()
	shot_bar.anchor_left = 0.72
	shot_bar.anchor_right = 0.965
	shot_bar.anchor_top = 0.12
	shot_bar.anchor_bottom = 0.145
	shot_bar.min_value = 0.0
	shot_bar.max_value = 100.0
	shot_bar.show_percentage = false
	shot_bar.visible = false
	var shot_bg := StyleBoxFlat.new()
	shot_bg.bg_color = Color(0.015,0.025,0.04,0.78)
	shot_bg.corner_radius_top_left = 7
	shot_bg.corner_radius_top_right = 7
	shot_bg.corner_radius_bottom_left = 7
	shot_bg.corner_radius_bottom_right = 7
	var shot_fill := StyleBoxFlat.new()
	shot_fill.bg_color = Color(0.95,0.48,0.08,0.96)
	shot_fill.corner_radius_top_left = 7
	shot_fill.corner_radius_top_right = 7
	shot_fill.corner_radius_bottom_left = 7
	shot_fill.corner_radius_bottom_right = 7
	shot_bar.add_theme_stylebox_override("background",shot_bg)
	shot_bar.add_theme_stylebox_override("fill",shot_fill)
	root.add_child(shot_bar)

	message = Label.new()
	message.anchor_left = 0.25
	message.anchor_right = 0.75
	message.anchor_top = 0.18
	message.anchor_bottom = 0.30
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size",38)
	root.add_child(message)

	var stick := Control.new()
	stick.name = "VirtualStick"
	stick.anchor_top = 1.0
	stick.offset_left = 28
	stick.offset_top = -248
	stick.offset_right = 238
	stick.offset_bottom = -38
	stick.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(stick)
	var base := ColorRect.new()
	base.color = Color(0.04,0.07,0.11,0.48)
	base.position = Vector2(10,10)
	base.size = Vector2(190,190)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stick.add_child(base)
	var knob := ColorRect.new()
	knob.name = "Knob"
	knob.color = Color(0.78,0.88,1.0,0.82)
	knob.position = Vector2(70,70)
	knob.size = Vector2(70,70)
	knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stick.add_child(knob)
	stick.gui_input.connect(_on_stick_input.bind(stick))

	_add_touch_button(root,"ŞUT","shoot",Vector2(-120,-150),Color(0.72,0.10,0.08,0.82))
	_add_touch_button(root,"PAS","pass_ball",Vector2(-238,-80),Color(0.08,0.30,0.72,0.82))
	_add_touch_button(root,"ARA","through_ball",Vector2(-18,-48),Color(0.06,0.44,0.30,0.82))
	_add_touch_button(root,"MÜD.","tackle",Vector2(-310,-175),Color(0.27,0.29,0.34,0.82))
	_add_touch_button(root,"DEĞİŞ","switch_player",Vector2(-18,-258),Color(0.34,0.22,0.62,0.82))
	_add_touch_button(root,"SPRINT","sprint",Vector2(-145,-258),Color(0.08,0.38,0.53,0.82))

func _add_touch_button(root: Control, caption: String, action: String, pos: Vector2, color: Color) -> void:
	var b := Button.new()
	b.text = caption
	b.anchor_left = 1.0
	b.anchor_top = 1.0
	b.anchor_right = 1.0
	b.anchor_bottom = 1.0
	b.offset_left = pos.x
	b.offset_top = pos.y
	b.offset_right = pos.x+104
	b.offset_bottom = pos.y+82
	b.add_theme_font_size_override("font_size",17)
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = 18
	style.corner_radius_top_right = 18
	style.corner_radius_bottom_left = 18
	style.corner_radius_bottom_right = 18
	b.add_theme_stylebox_override("normal",style)
	b.add_theme_stylebox_override("pressed",style)
	b.button_down.connect(_touch_down.bind(action))
	b.button_up.connect(_touch_up.bind(action))
	root.add_child(b)

func _on_stick_input(event: InputEvent, stick: Control) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			stick_pointer = event.index
			_set_stick(event.position,stick)
		elif event.index == stick_pointer:
			stick_pointer = -1
			mobile_stick = Vector2.ZERO
			_reset_stick_visual(stick)
	elif event is InputEventScreenDrag and event.index == stick_pointer:
		_set_stick(event.position,stick)

func _set_stick(pos: Vector2, stick: Control) -> void:
	mobile_stick = ((pos-stick.size*0.5)/82.0).limit_length(1.0)
	var knob := stick.get_node("Knob") as ColorRect
	knob.position = Vector2(70,70)+mobile_stick*52.0

func _reset_stick_visual(stick: Control) -> void:
	var knob := stick.get_node("Knob") as ColorRect
	knob.position = Vector2(70,70)

func _touch_down(action: String) -> void:
	Input.action_press(action)

func _touch_up(action: String) -> void:
	Input.action_release(action)

func _physics_process(delta: float) -> void:
	if paused:
		if Input.is_action_just_pressed("pause"):
			paused = false
			message.text = ""
		return

	remaining = maxf(0.0,remaining-delta)
	clock_label.text = "%02d:%02d" % [int(remaining)/60,int(remaining)%60]

	var stick_move := Input.get_vector("move_left","move_right","move_up","move_down")
	if mobile_stick.length() > 0.08:
		stick_move = mobile_stick
	var direction := Vector3(stick_move.x,0,stick_move.y)
	var stamina: float = controlled.get_meta("stamina")
	var sprinting := Input.is_action_pressed("sprint") and stamina > 0.02 and direction.length()>0.1
	stamina = clampf(stamina-(0.24 if sprinting else -0.10)*delta,0.0,1.0)
	controlled.set_meta("stamina",stamina)
	if stamina_bar:
		stamina_bar.value = stamina*100.0

	var pace := 11.8 if sprinting else 8.4
	var desired_velocity := direction*pace
	var acceleration := 26.0 if direction.length()>0.1 else 19.0
	controlled.velocity.x = move_toward(controlled.velocity.x,desired_velocity.x,acceleration*delta)
	controlled.velocity.z = move_toward(controlled.velocity.z,desired_velocity.z,acceleration*delta)
	controlled.move_and_slide()
	controlled.global_position.x = clampf(controlled.global_position.x,-FIELD_X*0.5+1.0,FIELD_X*0.5-1.0)
	controlled.global_position.z = clampf(controlled.global_position.z,-FIELD_Z*0.5+1.0,FIELD_Z*0.5-1.0)
	if direction.length()>0.1:
		controlled.rotation.y = atan2(-direction.x,-direction.z)
	_animate_actor(controlled,direction.length())

	_update_ai(delta)
	_update_possession(delta)
	_update_ball()
	_follow_camera(delta)

	if Input.is_action_just_pressed("pass_ball"):
		_pass_to_teammate(false)
	if Input.is_action_just_pressed("through_ball"):
		_pass_to_teammate(true)
	if Input.is_action_just_pressed("shoot"):
		shot_charge = 0.0
		shot_held = true
	if shot_held and Input.is_action_pressed("shoot"):
		shot_charge = minf(shot_charge+delta,1.4)
	if shot_held and Input.is_action_just_released("shoot"):
		_shoot(shot_charge)
		shot_held = false
	if shot_bar:
		shot_bar.value = clampf(shot_charge/1.4,0.0,1.0)*100.0
		shot_bar.visible = shot_held
	if Input.is_action_just_pressed("tackle"):
		_tackle()
	if Input.is_action_just_pressed("switch_player"):
		_switch_player()
	if Input.is_action_just_pressed("pause"):
		paused = true
		message.text = "DURAKLATILDI  •  START İLE DEVAM"
	if remaining <= 0.0:
		paused = true
		message.text = "MAÇ SONA ERDİ"

func _follow_camera(delta: float) -> void:
	var focus := controlled.global_position
	if ball and is_instance_valid(ball):
		focus = focus.lerp(ball.global_position,0.32)
	camera_target = camera_target.lerp(focus,clampf(delta*3.0,0.0,1.0))
	var desired := camera_target+Vector3(0.0,30.0,35.0)
	camera.global_position = camera.global_position.lerp(desired,clampf(delta*4.0,0.0,1.0))
	camera.look_at(camera_target+Vector3(0.0,0.5,0.0),Vector3.UP)

func _animate_actor(p: CharacterBody3D, amount: float) -> void:
	var gait: float = p.get_meta("gait")
	gait += get_physics_process_delta_time()*(11.0 if amount>0.1 else 2.0)
	p.set_meta("gait",gait)
	var swing := sin(gait)*clampf(amount,0.0,1.0)*0.6
	var l := p.get_node_or_null("LeftLeg") as MeshInstance3D
	var r := p.get_node_or_null("RightLeg") as MeshInstance3D
	var la := p.get_node_or_null("LeftArm") as MeshInstance3D
	var ra := p.get_node_or_null("RightArm") as MeshInstance3D
	if l: l.rotation.x = swing
	if r: r.rotation.x = -swing
	if la: la.rotation.x = -swing*0.7
	if ra: ra.rotation.x = swing*0.7

func _update_ai(delta: float) -> void:
	ai_kick_cooldown = maxf(0.0,ai_kick_cooldown-delta)
	for team_index in range(2):
		keeper_save_cooldown[team_index] = maxf(0.0,float(keeper_save_cooldown[team_index])-delta)
	var closest_away: CharacterBody3D
	var nearest_away := INF
	for opponent in away:
		var distance := opponent.global_position.distance_to(ball.global_position)
		if distance < nearest_away:
			nearest_away = distance
			closest_away = opponent

	for p in home + away:
		if p == controlled or p == ball_owner:
			continue
		var team := int(p.get_meta("team"))
		var shirt_number := int(p.get_meta("number"))
		var home_position: Vector3 = p.get_meta("home")
		var target := home_position
		var ball_flat := Vector3(ball.global_position.x,0.0,ball.global_position.z)

		# Goalkeepers guard the goal line and shift laterally with the ball.
		if shirt_number == 1:
			var goal_x := -FIELD_X*0.5+4.0 if team == 0 else FIELD_X*0.5-4.0
			var keeper_z := clampf(ball.global_position.z*0.82,-3.1,3.1)
			target = Vector3(goal_x,0.0,keeper_z)
			if absf(ball.global_position.x-goal_x)<15.0 and ball.global_position.y<3.0:
				target.z = clampf(ball.global_position.z*0.96,-3.35,3.35)
		else:
			if team == 1:
				if p == closest_away or p.global_position.distance_to(ball_flat)<8.0:
					target = ball_flat
				else:
					target = home_position.lerp(ball_flat,0.18)
			elif ball_owner != null and int(ball_owner.get_meta("team")) == 1 and p.global_position.distance_to(ball_flat)<13.0:
				target = home_position.lerp(ball_flat,0.42)
			elif ball_owner != null and int(ball_owner.get_meta("team")) == 0:
				# Teammates make staggered forward support runs instead of
				# standing on their original formation spots.
				var forward_run := 8.0 if home_position.x > -15.0 else 4.5
				var lane_shift := clampf(ball_flat.z-home_position.z,-8.0,8.0)*0.22
				target = home_position+Vector3(forward_run,0.0,lane_shift)

		var diff := target-p.global_position
		if diff.length()>0.65:
			var speed := 5.8 if shirt_number == 1 else (5.4 if team == 1 else 4.8)
			p.velocity.x = move_toward(p.velocity.x,diff.normalized().x*speed,18.0*delta)
			p.velocity.z = move_toward(p.velocity.z,diff.normalized().z*speed,18.0*delta)
			p.move_and_slide()
			p.rotation.y = atan2(-diff.x,-diff.z)
		else:
			p.velocity.x = move_toward(p.velocity.x,0.0,16.0*delta)
			p.velocity.z = move_toward(p.velocity.z,0.0,16.0*delta)
		_animate_actor(p,1.0 if diff.length()>0.65 else 0.0)
		p.global_position.x = clampf(p.global_position.x,-FIELD_X*0.5+1.0,FIELD_X*0.5-1.0)
		p.global_position.z = clampf(p.global_position.z,-FIELD_Z*0.5+1.0,FIELD_Z*0.5-1.0)

	# A keeper can parry an incoming shot before it reaches the goal plane.
	for keeper in [home[0],away[0]]:
		var team := int(keeper.get_meta("team"))
		if keeper == controlled or keeper_save_cooldown[team] > 0.0 or ball_owner == keeper:
			continue
		var goal_side := -1.0 if team == 0 else 1.0
		var approaching_goal := ball.linear_velocity.x*goal_side > 1.0
		var near_keeper := absf(ball.global_position.x-keeper.global_position.x)<1.7 and absf(ball.global_position.z-keeper.global_position.z)<1.9
		if approaching_goal and near_keeper and ball.global_position.y<2.8:
			ball_owner = null
			ball.global_position = keeper.global_position+Vector3(-goal_side*1.0,0.75,0.0)
			ball.linear_velocity = Vector3(-goal_side*randf_range(8.0,12.0),randf_range(1.5,3.0),randf_range(-3.0,3.0))
			keeper_save_cooldown[team] = 1.0
			if is_instance_valid(message):
				message.text = "KALECİ KURTARDI!"
				get_tree().create_timer(1.2).timeout.connect(func():
					if is_instance_valid(message) and message.text == "KALECİ KURTARDI!":
						message.text = ""
				)

	# Give the CPU carrier an actual dribble run instead of leaving it planted.
	if ball_owner != null and is_instance_valid(ball_owner) and int(ball_owner.get_meta("team")) == 1:
		var cpu_goal := Vector3(-FIELD_X*0.5+2.0,0.0,clampf(ball_owner.global_position.z*0.72,-8.0,8.0))
		var run_direction := cpu_goal-ball_owner.global_position
		if run_direction.length() > 0.1:
			var run := run_direction.normalized()
			ball_owner.velocity.x = move_toward(ball_owner.velocity.x,run.x*6.2,20.0*delta)
			ball_owner.velocity.z = move_toward(ball_owner.velocity.z,run.z*6.2,20.0*delta)
			ball_owner.move_and_slide()
			ball_owner.rotation.y = atan2(-run.x,-run.z)
			_animate_actor(ball_owner,1.0)
		var goal := Vector3(-FIELD_X*0.5-1.0,0.9,clampf(-ball.global_position.z*0.16,-2.8,2.8))
		var distance_to_goal := ball_owner.global_position.distance_to(goal)
		if distance_to_goal < 30.0 and ai_kick_cooldown <= 0.0:
			_kick((goal-ball.global_position).normalized(),randf_range(17.0,23.0),0.13)
			ai_kick_cooldown = 1.8

func _update_possession(_delta: float) -> void:
	if ball_owner != null and is_instance_valid(ball_owner):
		var forward := -ball_owner.global_transform.basis.z
		var target := ball_owner.global_position+forward*0.88+Vector3(0,0.34,0)
		ball.global_position = ball.global_position.lerp(target,0.48)
		ball.linear_velocity = Vector3.ZERO
		return

	if ball.linear_velocity.length() > 5.5:
		return
	var candidate: CharacterBody3D
	var nearest := 1.55
	for p in home + away:
		var distance := p.global_position.distance_to(ball.global_position)
		if distance < nearest:
			candidate = p
			nearest = distance
	if candidate != null:
		ball_owner = candidate
		if int(candidate.get_meta("team")) == 0:
			_select(candidate)

func _update_ball() -> void:
	if ball.global_position.x < -FIELD_X*0.5-2.0 and absf(ball.global_position.z)<3.8:
		score.y += 1
		_goal_reset()
	elif ball.global_position.x > FIELD_X*0.5+2.0 and absf(ball.global_position.z)<3.8:
		score.x += 1
		_goal_reset()
	elif ball.global_position.y < -2.0 or absf(ball.global_position.z)>FIELD_Z*0.5+7.0:
		ball_owner = home[9]
		ball.global_position = home[9].global_position+Vector3(0,0.4,0)
		ball.linear_velocity = Vector3.ZERO
	score_label.text = "DERBI   %d  —  %d" % [score.x,score.y]

func _goal_reset() -> void:
	ball_owner = home[9]
	ball.global_position = home[9].global_position+Vector3(0,0.45,0)
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	_select(home[9])
	message.text = "GOOOL!"
	get_tree().create_timer(1.5).timeout.connect(func():
		if is_instance_valid(message):
			message.text = ""
	)

func _pass_to_teammate(through: bool) -> void:
	if ball_owner != controlled:
		return
	var best: CharacterBody3D
	var best_value := -INF
	for mate in home:
		if mate == controlled:
			continue
		var delta_pos := mate.global_position-controlled.global_position
		var distance := delta_pos.length()
		if distance < 3.0 or distance > (38.0 if through else 30.0):
			continue
		var value := delta_pos.normalized().dot(-controlled.global_transform.basis.z)*2.2-distance*0.012
		for defender in away:
			if defender.global_position.distance_to(controlled.global_position.lerp(mate.global_position,0.5))<2.4:
				value -= 0.35
		if through:
			value += maxf(0.0,delta_pos.x)*0.025
		if value > best_value:
			best_value = value
			best = mate
	if best != null:
		var lead := best.global_position+best.velocity*0.32
		var direction := (lead-ball.global_position).normalized()
		_kick(direction,17.0 if through else 13.5,0.10 if not through else 0.15)

func _shoot(charge: float) -> void:
	if ball_owner != controlled:
		return
	var target := Vector3(FIELD_X*0.5+1.0,1.0,clampf(-controlled.global_position.z*0.12,-2.8,2.8))
	var distance := controlled.global_position.distance_to(target)
	var power := lerpf(19.0,31.0,clampf(charge/1.4,0.0,1.0))
	var accuracy := clampf(1.0-distance/180.0,0.58,0.94)
	target.z += randf_range(-1.0,1.0)*(1.0-accuracy)*5.0
	_kick((target-ball.global_position).normalized(),power,lerpf(0.11,0.19,clampf(charge/1.4,0.0,1.0)))

func _kick(direction: Vector3, power: float, lift: float) -> void:
	ball_owner = null
	ball.sleeping = false
	ball.global_position.y = maxf(ball.global_position.y,0.48)
	ball.linear_velocity = direction.normalized()*power+Vector3.UP*power*lift
	ball.apply_torque_impulse(Vector3(randf_range(-1,1),randf_range(-2,2),randf_range(-1,1))*1.8)

func _tackle() -> void:
	var nearest_opponent: CharacterBody3D
	var best_distance := 2.7
	for opponent in away:
		var distance := opponent.global_position.distance_to(controlled.global_position)
		if distance < best_distance:
			best_distance = distance
			nearest_opponent = opponent
	if nearest_opponent != null and (ball_owner == nearest_opponent or ball.global_position.distance_to(nearest_opponent.global_position)<2.0):
		ball_owner = controlled
		ball.global_position = controlled.global_position-controlled.global_transform.basis.z*0.82+Vector3(0,0.38,0)
		ball.linear_velocity = Vector3.ZERO

func _switch_player() -> void:
	var nearest_player := controlled
	var best := INF
	for p in home:
		if p == controlled:
			continue
		var distance := p.global_position.distance_to(ball.global_position)
		if distance < best:
			best = distance
			nearest_player = p
	_select(nearest_player)
