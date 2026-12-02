extends "res://scripts/game.gd"

# DERBI native gameplay layer. Keeps the original scene bootstrap but replaces
# the prototype crowd, player actors, touch controls and match loop.
var ball_owner: CharacterBody3D
var shot_charge := 0.0
var shot_held := false
var ai_kick_cooldown := 0.0
var mobile_stick := Vector2.ZERO
var stick_pointer := -1

func _build_pitch() -> void:
	super._build_pitch()
	var floor_body := StaticBody3D.new()
	floor_body.position = Vector3(0,-0.32,0)
	var floor_collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(FIELD_X,0.5,FIELD_Z)
	floor_collision.shape = floor_shape
	floor_body.add_child(floor_collision)
	add_child(floor_body)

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
	add_child(p)
	return p

func _build_hud() -> void:
	super._build_hud()
	var layer := CanvasLayer.new()
	layer.layer = 12
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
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
	elif event is InputEventScreenDrag and event.index == stick_pointer:
		_set_stick(event.position,stick)

func _set_stick(pos: Vector2, stick: Control) -> void:
	mobile_stick = ((pos-stick.size*0.5)/82.0).limit_length(1.0)
	var knob := stick.get_node("Knob") as ColorRect
	knob.position = Vector2(70,70)+mobile_stick*52.0

func _touch_down(action: String) -> void:
	Input.action_press(action)

func _touch_up(action: String) -> void:
	Input.action_release(action)

func _physics_process(delta: float) -> void:
	if paused:
		if Input.is_action_just_pressed("pause"):
			paused = false
			toast.text = ""
		return
	match_time = maxf(0.0,match_time-delta)
	hud_clock.text = "%02d:%02d" % [int(match_time)/60,int(match_time)%60]
	var stick_move := Input.get_vector("move_left","move_right","move_up","move_down")
	if mobile_stick.length() > 0.08:
		stick_move = mobile_stick
	var direction := Vector3(stick_move.x,0,stick_move.y)
	var stamina: float = controlled.get_meta("stamina")
	var sprinting := Input.is_action_pressed("sprint") and stamina > 0.02
	stamina = clampf(stamina-(0.2 if sprinting and direction.length()>0.1 else -0.12)*delta,0.0,1.0)
	controlled.set_meta("stamina",stamina)
	var pace := 12.0 if sprinting else 8.6
	controlled.velocity.x = direction.x*pace
	controlled.velocity.z = direction.z*pace
	controlled.move_and_slide()
	if direction.length()>0.1:
		controlled.rotation.y = atan2(direction.x,direction.z)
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
	if Input.is_action_just_pressed("tackle"):
		_tackle()
	if Input.is_action_just_pressed("switch_player"):
		_switch_player()
	if Input.is_action_just_pressed("pause"):
		paused = true
		toast.text = "DURAKLATILDI  •  START İLE DEVAM"
	if match_time <= 0.0:
		paused = true
		toast.text = "MAÇ SONA ERDİ"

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
	var closest: CharacterBody3D
	var nearest := INF
	for p in away_players:
		var d := p.global_position.distance_to(ball.global_position)
		if d < nearest:
			nearest = d
			closest = p
	for p in players:
		if p == controlled: continue
		var team := int(p.get_meta("team"))
		var home: Vector3 = p.get_meta("home")
		var target := home
		if team == 1:
			target = ball.global_position if p == closest or p.global_position.distance_to(ball.global_position)<8.0 else home.lerp(Vector3(ball.global_position.x,0,ball.global_position.z),0.18)
		elif p.global_position.distance_to(ball.global_position)<12.0:
			target = home.lerp(Vector3(ball.global_position.x,0,ball.global_position.z),0.35)
		var diff := target-p.global_position
		if diff.length()>0.7:
			p.velocity.x = diff.normalized().x*(5.2 if team==1 else 4.6)
			p.velocity.z = diff.normalized().z*(5.2 if team==1 else 4.6)
			p.move_and_slide()
			p.rotation.y = atan2(diff.x,diff.z)
		_animate_actor(p,1.0 if diff.length()>0.7 else 0.0)
		if int(p.get_meta("number")) == 1:
			var gx := -FIELD_X*0.5+2.0 if team==0 else FIELD_X*0.5-2.0
			p.global_position = p.global_position.lerp(Vector3(gx,0,clampf(ball.global_position.z,-3.0,3.0)),0.03)
	if ball_owner and int(ball_owner.get_meta("team"))==1 and ai_kick_cooldown<=0.0:
		var target_goal := Vector3(-FIELD_X*0.5-1.0,0.9,randf_range(-2.6,2.6))
		_kick((target_goal-ball.global_position).normalized(),randf_range(15.0,23.0),0.14)
		ai_kick_cooldown = 1.4

func _update_possession(_delta: float) -> void:
	if ball_owner and is_instance_valid(ball_owner):
		var target := ball_owner.global_position-ball_owner.global_transform.basis.z*0.86+Vector3(0,0.34,0)
		ball.global_position = ball.global_position.lerp(target,0.42)
		ball.linear_velocity = Vector3.ZERO
		return
	var candidate: CharacterBody3D
	var nearest := 1.65
	for p in players:
		var d := p.global_position.distance_to(ball.global_position)
		if d<nearest and ball.linear_velocity.length()<5.0:
			candidate = p
			nearest = d
	if candidate:
		ball_owner = candidate
		if int(candidate.get_meta("team"))==0:
			_select_player(candidate)

func _update_ball() -> void:
	if ball.global_position.x < -FIELD_X*0.5-2.0 and absf(ball.global_position.z)<3.8:
		score_away += 1
		_goal_reset()
	elif ball.global_position.x > FIELD_X*0.5+2.0 and absf(ball.global_position.z)<3.8:
		score_home += 1
		_goal_reset()
	elif ball.global_position.y < -2.0 or absf(ball.global_position.z)>FIELD_Z*0.5+7.0:
		ball_owner = home_players[9]
		ball.global_position = home_players[9].global_position+Vector3(0,0.4,0)
		ball.linear_velocity = Vector3.ZERO
	hud_score.text = "DERBI   %d  —  %d" % [score_home,score_away]

func _goal_reset() -> void:
	ball_owner = home_players[9]
	ball.global_position = home_players[9].global_position+Vector3(0,0.45,0)
	ball.linear_velocity = Vector3.ZERO
	_select_player(home_players[9])
	toast.text = "GOOOL!"
	get_tree().create_timer(1.5).timeout.connect(func(): toast.text = "")

func _pass_to_teammate(through: bool) -> void:
	if ball_owner != controlled: return
	var best: CharacterBody3D
	var best_value := -INF
	for mate in home_players:
		if mate == controlled: continue
		var delta_pos := mate.global_position-controlled.global_position
		if delta_pos.length()<3.0: continue
		var value := delta_pos.normalized().x*2.2-delta_pos.length()*0.012
		for defender in away_players:
			if defender.global_position.distance_to(controlled.global_position.lerp(mate.global_position,0.5))<2.4:
				value -= 0.35
		if through:
			value += maxf(0.0,delta_pos.x)*0.025
		if value>best_value:
			best_value=value
			best=mate
	if best:
		var lead := best.global_position+best.velocity*0.3
		_kick((lead-ball.global_position).normalized(),17.0 if through else 13.5,0.12)

func _shoot(charge: float) -> void:
	if ball_owner != controlled: return
	var target := Vector3(FIELD_X*0.5+1.0,1.0,randf_range(-2.7,2.7))
	var power := lerpf(19.0,31.0,clampf(charge/1.4,0.0,1.0))
	_kick((target-ball.global_position).normalized(),power,0.17)

func _kick(dir: Vector3, power: float, lift: float) -> void:
	ball_owner = null
	ball.sleeping = false
	ball.global_position.y = maxf(ball.global_position.y,0.48)
	ball.linear_velocity = dir.normalized()*power+Vector3.UP*power*lift
	ball.apply_torque_impulse(Vector3(randf_range(-1,1),randf_range(-2,2),randf_range(-1,1))*1.8)

func _tackle() -> void:
	for p in away_players:
		if p.global_position.distance_to(controlled.global_position)<2.6 and (ball_owner==p or ball.global_position.distance_to(p.global_position)<2.0):
			ball_owner=controlled
			ball.global_position=controlled.global_position-controlled.global_transform.basis.z*0.8+Vector3(0,0.4,0)
			ball.linear_velocity=Vector3.ZERO
			return

func _switch_player() -> void:
	var nearest_player := controlled
	var best := INF
	for p in home_players:
		var d := p.global_position.distance_to(ball.global_position)
		if p!=controlled and d<best:
			best=d
			nearest_player=p
	_select_player(nearest_player)
