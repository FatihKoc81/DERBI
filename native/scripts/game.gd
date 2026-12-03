extends Node3D

const FIELD_X := 108.0
const FIELD_Z := 70.0
const RUN_SPEED := 8.8
const SPRINT_SPEED := 12.5

var home: Array[CharacterBody3D] = []
var away: Array[CharacterBody3D] = []
var controlled: CharacterBody3D
var ball: RigidBody3D
var camera: Camera3D
var score := Vector2i.ZERO
var remaining := 300.0
var paused := false
var score_label: Label
var clock_label: Label
var message: Label
var touch_axis := Vector2.ZERO
var touch_origin := Vector2(170,850)
var goal_locked := false
var ball_owner: CharacterBody3D
var ai_shot_cooldown := 0.0

func _ready() -> void:
	_build_world()
	_build_pitch()
	_build_stadium()
	_build_goals()
	_build_players()
	_build_ball()
	_build_camera()
	_build_hud()
	_select(home[9])
	ball.global_position = controlled.global_position + Vector3(0.0,0.45,-1.15)

func material(c: Color, roughness := 0.8, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = roughness
	m.metallic = metallic
	return m

func box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	n.mesh = mesh
	n.position = pos
	n.material_override = mat
	parent.add_child(n)
	return n

func _build_world() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.008,0.016,0.045)
	sky_mat.sky_horizon_color = Color(0.11,0.16,0.25)
	sky_mat.ground_bottom_color = Color(0.008,0.012,0.018)
	sky.sky_material = sky_mat
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.12
	env.glow_enabled = true
	env.glow_intensity = 0.3
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-54,-28,0)
	sun.light_color = Color(0.72,0.82,1.0)
	sun.light_energy = 0.7
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 145.0
	add_child(sun)
	for p in [Vector3(-48,27,-38),Vector3(48,27,-38),Vector3(-48,27,38),Vector3(48,27,38)]:
		var flood := SpotLight3D.new()
		flood.position = p
		flood.look_at(Vector3.ZERO,Vector3.UP)
		flood.light_color = Color(0.78,0.86,1.0)
		flood.light_energy = 10000.0
		flood.spot_range = 100.0
		flood.spot_angle = 58.0
		add_child(flood)

func _build_pitch() -> void:
	box(self,Vector3(FIELD_X,0.5,FIELD_Z),Vector3(0,-0.3,0),material(Color(0.025,0.04,0.035)))
	# Physical ground: the visible turf alone has no collision in Godot.
	var ground := StaticBody3D.new()
	ground.position = Vector3(0,-0.25,0)
	var ground_collision := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(FIELD_X,0.5,FIELD_Z)
	ground_collision.shape = ground_shape
	ground.add_child(ground_collision)
	add_child(ground)
	for i in range(18):
		var c := Color(0.075,0.39,0.16) if i%2==0 else Color(0.055,0.32,0.125)
		box(self,Vector3(FIELD_X/18.0+0.03,0.12,FIELD_Z),Vector3(-FIELD_X/2+FIELD_X/36+i*FIELD_X/18,0,0),material(c,0.96))
	var white := material(Color(0.92,0.96,0.91))
	var y := 0.09
	box(self,Vector3(0.16,y,FIELD_Z),Vector3(0,y/2,0),white)
	box(self,Vector3(FIELD_X,y,0.16),Vector3(0,y/2,-FIELD_Z/2),white)
	box(self,Vector3(FIELD_X,y,0.16),Vector3(0,y/2,FIELD_Z/2),white)
	for x in [-FIELD_X/2,FIELD_X/2]:
		box(self,Vector3(0.16,y,FIELD_Z),Vector3(x,y/2,0),white)
		var dir := -1.0 if x<0 else 1.0
		box(self,Vector3(16,y,38),Vector3(x-dir*8,y/2,0),white)
		box(self,Vector3(6,y,20),Vector3(x-dir*3,y/2,0),white)
	var circle := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 9.05
	ring.outer_radius = 9.16
	circle.mesh = ring
	circle.position.y = 0.1
	circle.rotation_degrees.x = 90
	circle.material_override = white
	add_child(circle)

func _build_stadium() -> void:
	var stand := material(Color(0.035,0.055,0.09))
	var palette := [Color(0.12,0.19,0.31),Color(0.55,0.12,0.12),Color(0.78,0.68,0.42),Color(0.8,0.82,0.84)]
	for side in [-1,1]:
		for tier in range(12):
			var z := side*(FIELD_Z/2+5+tier*1.3)
			var y := 1.8+tier*0.8
			box(self,Vector3(FIELD_X+18,1.0,1.6),Vector3(0,y,z),stand)
			# Render an entire seating row with one MultiMesh instead of 90 nodes.
			var seats := MultiMesh.new()
			var seat_mesh := BoxMesh.new()
			seat_mesh.size = Vector3(0.52,0.42,0.42)
			seats.transform_format = MultiMesh.TRANSFORM_3D
			seats.mesh = seat_mesh
			seats.instance_count = 90
			for col in range(90):
				seats.set_instance_transform(col, Transform3D(Basis.IDENTITY, Vector3(-55+col*1.24,y+0.55,z+side*0.35)))
			var seat_row := MultiMeshInstance3D.new()
			seat_row.multimesh = seats
			seat_row.material_override = material(palette[tier%palette.size()],0.7)
			add_child(seat_row)
	for side in [-1,1]:
		for tier in range(11):
			box(self,Vector3(1.5,0.9,FIELD_Z+16),Vector3(side*58,1.8+tier*0.8,0),stand)
		box(self,Vector3(FIELD_X+25,1.0,3.0),Vector3(0,14,side*49),stand)
		box(self,Vector3(FIELD_X+20,0.2,0.2),Vector3(0,12.7,side*46),material(Color(0.68,0.84,1.0),0.25,0.2))

func _build_goals() -> void:
	var white := material(Color(0.94,0.96,0.94),0.35,0.1)
	for x in [-FIELD_X/2-2,FIELD_X/2+2]:
		for z in [-3.66,3.66]:
			box(self,Vector3(0.22,2.44,0.22),Vector3(x,1.22,z),white)
		box(self,Vector3(0.22,0.22,7.5),Vector3(x,2.44,0),white)

func _add_limb(parent: Node3D, x: float, y: float, length: float, radius: float, limb_material: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(x,y,0)
	parent.add_child(pivot)
	var limb := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = radius
	capsule.height = length
	limb.mesh = capsule
	limb.position.y = -length*0.38
	limb.material_override = limb_material
	pivot.add_child(limb)
	var boot := MeshInstance3D.new()
	var boot_mesh := BoxMesh.new()
	boot_mesh.size = Vector3(radius*2.2,radius*0.9,radius*3.2)
	boot.mesh = boot_mesh
	boot.position = Vector3(0,-length*0.82,-0.08)
	boot.material_override = material(Color(0.025,0.03,0.04),0.55)
	pivot.add_child(boot)
	return pivot

func _animate_player(p: CharacterBody3D, moving: bool) -> void:
	var swing := sin(Time.get_ticks_msec()*0.012)*0.62 if moving else 0.0
	var left_arm: Node3D = p.get_meta("left_arm")
	var right_arm: Node3D = p.get_meta("right_arm")
	var left_leg: Node3D = p.get_meta("left_leg")
	var right_leg: Node3D = p.get_meta("right_leg")
	left_arm.rotation.x = swing
	right_arm.rotation.x = -swing
	left_leg.rotation.x = -swing*0.85
	right_leg.rotation.x = swing*0.85

func _make_player(team: int, number: int, pos: Vector3) -> CharacterBody3D:
	var p := CharacterBody3D.new()
	p.position = pos
	p.set_meta("team",team)
	p.set_meta("home",pos)
	var kit := material(Color(0.025,0.16,0.78) if team==0 else Color(0.82,0.045,0.035),0.4)
	var torso := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.42
	capsule.height = 1.75
	torso.mesh = capsule
	torso.position.y = 0.94
	torso.material_override = kit
	p.add_child(torso)
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.24
	sphere.height = 0.48
	head.mesh = sphere
	head.position.y = 1.94
	head.material_override = material(Color(0.72,0.49,0.34))
	p.add_child(head)
	var shorts := MeshInstance3D.new()
	var short_mesh := BoxMesh.new()
	short_mesh.size = Vector3(0.72,0.32,0.48)
	shorts.mesh = short_mesh
	shorts.position.y = 0.36
	shorts.material_override = material(Color(0.03,0.04,0.06) if team==0 else Color(0.92,0.92,0.9))
	p.add_child(shorts)
	var sock_mat := material(Color(0.9,0.92,0.94),0.55)
	var left_arm := _add_limb(p,-0.47,1.43,0.76,0.13,kit)
	var right_arm := _add_limb(p,0.47,1.43,0.76,0.13,kit)
	var left_leg := _add_limb(p,-0.2,0.55,0.78,0.15,sock_mat)
	var right_leg := _add_limb(p,0.2,0.55,0.78,0.15,sock_mat)
	p.set_meta("left_arm",left_arm)
	p.set_meta("right_arm",right_arm)
	p.set_meta("left_leg",left_leg)
	p.set_meta("right_leg",right_leg)
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.8
	col.shape = shape
	col.position.y = 0.9
	p.add_child(col)
	add_child(p)
	return p

func _build_players() -> void:
	var f := [Vector2(-49,0),Vector2(-37,-23),Vector2(-39,-8),Vector2(-39,8),Vector2(-37,23),Vector2(-20,-20),Vector2(-21,-7),Vector2(-21,7),Vector2(-20,20),Vector2(-7,-9),Vector2(-7,9)]
	for i in range(11):
		home.append(_make_player(0,i,Vector3(f[i].x,0,f[i].y)))
		away.append(_make_player(1,i,Vector3(-f[i].x,0,-f[i].y)))

func _build_ball() -> void:
	ball = RigidBody3D.new()
	ball.position = Vector3(-3,0.55,0)
	ball.mass = 0.43
	ball.linear_damp = 0.2
	ball.angular_damp = 0.15
	ball.continuous_cd = true
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.34
	sphere.height = 0.68
	mesh.mesh = sphere
	mesh.material_override = material(Color(0.96,0.96,0.9),0.25)
	ball.add_child(mesh)
	var col := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.34
	col.shape = shape
	ball.add_child(col)
	add_child(ball)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.current = true
	camera.fov = 48
	camera.near = 0.08
	camera.far = 260
	add_child(camera)
	camera.position = Vector3(0,34,42)
	camera.look_at(Vector3.ZERO,Vector3.UP)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var top := ColorRect.new()
	top.color = Color(0.01,0.02,0.04,0.82)
	top.size = Vector2(1920,82)
	layer.add_child(top)
	score_label = Label.new()
	score_label.text = "DERBI     0  —  0"
	score_label.position = Vector2(70,18)
	score_label.add_theme_font_size_override("font_size",36)
	top.add_child(score_label)
	clock_label = Label.new()
	clock_label.position = Vector2(1740,20)
	clock_label.add_theme_font_size_override("font_size",34)
	top.add_child(clock_label)
	message = Label.new()
	message.position = Vector2(760,180)
	message.add_theme_font_size_override("font_size",56)
	layer.add_child(message)
	var touch_ui := Control.new()
	touch_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(touch_ui)
	_add_touch_button(touch_ui,"PAS",Vector2(1450,850),"pass_ball")
	_add_touch_button(touch_ui,"ŞUT",Vector2(1640,850),"shoot")
	_add_touch_button(touch_ui,"ARA PAS",Vector2(1640,720),"through_ball")
	_add_touch_button(touch_ui,"MÜDAHALE",Vector2(1450,720),"tackle")
	_add_touch_button(touch_ui,"OYUNCU",Vector2(1780,720),"switch_player",Vector2(120,92))
	_add_touch_button(touch_ui,"SPRINT",Vector2(1450,970),"sprint")

func _select(p: CharacterBody3D) -> void:
	controlled = p
	for pl in home:
		pl.get_child(0).scale = Vector3.ONE*(1.07 if pl==p else 1.0)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and event.position.x < 520:
			touch_origin = event.position
		elif not event.pressed and event.position.x < 620:
			touch_axis = Vector2.ZERO
	if event is InputEventScreenDrag and event.position.x<620:
		touch_axis = ((event.position-touch_origin)/105.0).limit_length(1.0)

func _press_action(action: String) -> void:
	Input.action_press(action)

func _release_action(action: String) -> void:
	Input.action_release(action)

func _add_touch_button(parent: Control, label_text: String, pos: Vector2, action: String, button_size := Vector2(142,92)) -> void:
	var button := Button.new()
	button.text = label_text
	button.position = pos
	button.size = button_size
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 25)
	button.modulate = Color(1,1,1,0.88)
	button.button_down.connect(_press_action.bind(action))
	button.button_up.connect(_release_action.bind(action))
	parent.add_child(button)

func _physics_process(delta: float) -> void:
	if paused:
		if Input.is_action_just_pressed("pause"):
			paused = false
			message.text = ""
		return
	remaining = maxf(0.0,remaining-delta)
	clock_label.text = "%02d:%02d" % [int(remaining)/60,int(remaining)%60]
	var axis := Input.get_vector("move_left","move_right","move_up","move_down")
	if touch_axis.length()>0.08:
		axis = touch_axis
	var dir := Vector3(axis.x,0,axis.y)
	if controlled:
		var pace := SPRINT_SPEED if Input.is_action_pressed("sprint") else RUN_SPEED
		controlled.velocity.x = dir.x*pace
		controlled.velocity.z = dir.z*pace
		controlled.move_and_slide()
		if dir.length()>0.1:
			controlled.rotation.y = atan2(-dir.x,-dir.z)
			controlled.get_child(0).position.y = 0.94+abs(sin(Time.get_ticks_msec()*0.018))*0.035
		_animate_player(controlled,dir.length()>0.1)
		_update_ai(delta)
		_update_ball_control()
		_follow_camera(delta)
		if Input.is_action_just_pressed("pass_ball"):
			_pass_ball(false)
		if Input.is_action_just_pressed("shoot"):
			_shoot_ball()
		if Input.is_action_just_pressed("through_ball"):
			_pass_ball(true)
		if Input.is_action_just_pressed("tackle"):
			_tackle()
		if Input.is_action_just_pressed("switch_player"):
			_switch_player()
		if Input.is_action_just_pressed("pause"):
			paused = true
			message.text = "DURAKLATILDI  •  START İLE DEVAM"
	_update_score()
	if remaining<=0:
		paused = true
		message.text = "MAÇ SONA ERDİ"

func _update_ai(delta: float) -> void:
	ai_shot_cooldown = maxf(0.0, ai_shot_cooldown-delta)
	for p in home+away:
		if p==controlled or p==ball_owner:
			continue
		var home_pos: Vector3 = p.get_meta("home")
		var team := int(p.get_meta("team"))
		var target := home_pos
		if team==1 and ball_owner==null and p.global_position.distance_to(ball.global_position)<18.0:
			target = Vector3(lerpf(home_pos.x,ball.global_position.x,0.72),0,lerpf(home_pos.z,ball.global_position.z,0.72))
		elif team==0 and ball_owner!=null and int(ball_owner.get_meta("team"))==1 and p.global_position.distance_to(ball.global_position)<15.0:
			target = Vector3(lerpf(home_pos.x,ball.global_position.x,0.48),0,lerpf(home_pos.z,ball.global_position.z,0.48))
		elif team==1 and ball_owner!=null and int(ball_owner.get_meta("team"))==0 and p.global_position.distance_to(ball.global_position)<12.0:
			target = Vector3(lerpf(home_pos.x,ball.global_position.x,0.42),0,lerpf(home_pos.z,ball.global_position.z,0.42))
		if team==0 and home_pos.x < -45.0:
			target = Vector3(-50.0,0.0,clampf(ball.global_position.z*0.35,-3.0,3.0))
		elif team==1 and home_pos.x > 45.0:
			target = Vector3(50.0,0.0,clampf(ball.global_position.z*0.35,-3.0,3.0))
		var d := target-p.global_position
		if d.length()>0.7:
			p.velocity.x = d.normalized().x*4.8
			p.velocity.z = d.normalized().z*4.8
			p.move_and_slide()
			p.rotation.y = atan2(-d.x,-d.z)
			_animate_player(p,true)
		else:
			_animate_player(p,false)
			p.velocity.x = move_toward(p.velocity.x,0.0,12.0*delta)
			p.velocity.z = move_toward(p.velocity.z,0.0,12.0*delta)
		p.global_position.x = clampf(p.global_position.x,-FIELD_X/2+1.0,FIELD_X/2-1.0)
		p.global_position.z = clampf(p.global_position.z,-FIELD_Z/2+1.0,FIELD_Z/2-1.0)
	if ball_owner==null:
		var closest: CharacterBody3D
		var closest_distance := 2.0
		for p in away:
			var d := p.global_position.distance_to(ball.global_position)
			if d<closest_distance:
				closest_distance=d
				closest=p
		if closest!=null:
			ball_owner=closest
	elif int(ball_owner.get_meta("team"))==1:
		var attack_distance := absf(ball_owner.global_position.x+FIELD_X/2)
		if attack_distance<28.0 and ai_shot_cooldown<=0.0:
			ball_owner=null
			ball.linear_velocity=Vector3(-17.0,3.2,clampf(-ball.global_position.z*0.12,-1.5,1.5))
			ai_shot_cooldown=2.0

func _update_ball_control() -> void:
	if ball_owner!=null and is_instance_valid(ball_owner):
		var owner_forward := -ball_owner.global_transform.basis.z
		ball.global_position = ball_owner.global_position+owner_forward*1.15+Vector3.UP*0.42
		ball.linear_velocity = ball_owner.velocity*0.82
		ball.angular_velocity = Vector3.ZERO
		return
	if ball.global_position.y<0.7:
		var closest: CharacterBody3D
		var best := 1.75
		for p in home:
			var d := p.global_position.distance_to(ball.global_position)
			if d<best:
				best=d
				closest=p
		if closest!=null:
			ball_owner=closest

func _pass_ball(through: bool) -> void:
	if controlled==null or ball_owner!=controlled:
		return
	var forward := -controlled.global_transform.basis.z
	var target: CharacterBody3D
	var best_score := -INF
	for teammate in home:
		if teammate==controlled:
			continue
		var offset := teammate.global_position-controlled.global_position
		var distance := offset.length()
		if distance<2.0 or distance>34.0:
			continue
		var forward_score := offset.normalized().dot(forward)
		var candidate_score := forward_score*2.0-distance/40.0
		if candidate_score>best_score:
			best_score=candidate_score
			target=teammate
	if target==null:
		_release_ball(forward*13.0+Vector3.UP*1.4)
		return
	var target_pos := target.global_position
	if through:
		target_pos += (-target.global_transform.basis.z)*5.0
	var direction := (target_pos-ball.global_position).normalized()
	var power := 13.5 if not through else 17.0
	_release_ball(direction*power+Vector3.UP*(1.0 if not through else 1.8))

func _shoot_ball() -> void:
	if controlled==null or ball_owner!=controlled:
		return
	var target := Vector3(FIELD_X/2+2.0,1.1,clampf(-controlled.global_position.z*0.18,-2.8,2.8))
	var direction := (target-ball.global_position).normalized()
	var distance := controlled.global_position.distance_to(target)
	var power := clampf(19.0+distance*0.055,19.0,25.0)
	_release_ball(direction*power+Vector3.UP*clampf(2.0+distance*0.018,2.0,3.4))

func _release_ball(velocity: Vector3) -> void:
	ball_owner=null
	ball.sleeping=false
	ball.global_position.y=maxf(ball.global_position.y,0.48)
	ball.linear_velocity=velocity

func _tackle() -> void:
	for p in away:
		if p.global_position.distance_to(controlled.global_position)<2.4:
			ball_owner=controlled
			ball.global_position=controlled.global_position+(-controlled.global_transform.basis.z)*1.0+Vector3.UP*0.4
			ball.linear_velocity=Vector3.ZERO
			return

func _switch_player() -> void:
	var nearest := controlled
	var best := INF
	for p in home:
		var d := p.global_position.distance_to(ball.global_position)
		if p!=controlled and d<best:
			best=d
			nearest=p
	if ball_owner==controlled:
		ball_owner=null
	_select(nearest)
	if ball_owner!=null and int(ball_owner.get_meta("team"))==0:
		ball_owner=nearest

func _update_score() -> void:
	if goal_locked:
		return
	if ball.global_position.y < -2:
		ball_owner=null
		ball.global_position = Vector3.ZERO
		ball.linear_velocity = Vector3.ZERO
	if ball.global_position.x < -FIELD_X/2-2 and absf(ball.global_position.z)<3.8:
		goal_locked = true
		score.y += 1
		_reset_goal()
	elif ball.global_position.x > FIELD_X/2+2 and absf(ball.global_position.z)<3.8:
		goal_locked = true
		score.x += 1
		_reset_goal()
	score_label.text = "DERBI     %d  —  %d" % [score.x,score.y]

func _reset_goal() -> void:
	ball_owner=null
	ball.global_position = Vector3(0,0.55,0)
	ball.linear_velocity = Vector3.ZERO
	message.text = "GOOOL!"
	await get_tree().create_timer(1.5).timeout
	message.text = ""
	goal_locked = false

func _follow_camera(delta: float) -> void:
	var focus := controlled.global_position.lerp(ball.global_position,0.34)
	var target := focus+Vector3(0,34,42)
	camera.global_position = camera.global_position.lerp(target,1.0-exp(-2.8*delta))
	camera.look_at(focus,Vector3.UP)