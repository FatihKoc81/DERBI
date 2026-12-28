extends SceneTree
var gs: Node
var m: Node
var errors: Array[String] = []
func _initialize() -> void:
	call_deferred("_run")

func ok(cond: bool, title: String) -> void:
	if not cond:
		errors.append(title)
		printerr("FAIL: ", title)
	else:
		print("PASS: ", title)

func btn(d: int, b: int, pressed: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = d
	e.button_index = b
	e.pressed = pressed
	Input.parse_input_event(e)

func axis(d: int, a: int, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = d
	e.axis = a
	e.axis_value = value
	Input.parse_input_event(e)

func frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame

func holder_fixture(team: int) -> void:
	var p: Footballer = m.seat_player(team)
	for q in m.players:
		q.stun = 0.0
		q.vel = Vector3.ZERO
		q.anim = "run"
		q.touch_cd = 0.0
		q.skill_cd=0.0; q.skill_dur=0.0; q.skill_ist=0.0; q.shield_t=0.0; q.evade_t=0.0
		if q != p:
			q.position = Vector3(-36.0 if q.team == 0 else 36.0, 0, -30.0 + 5.0 * q.slot.y)
	p.position = Vector3(-10 if team == 0 else 10, 0, 0)
	p.facing = atan2(m.dir_of(team),0.0)
	m.holder = p
	m.last_touch = p
	m.pass_target = null
	m.kick_lock = 0.0
	m.ball.position = p.position + p.forward()*0.5 + Vector3(0, Ball.R, 0)
	m.ball.vel = Vector3.ZERO
	m.state = "play"
	m.state_t = 5.0
	m._seat_set(0,"switch_cd",10.0)
	m._seat_set(1,"switch_cd",10.0)
	m.haz.clear()

func _run() -> void:
	gs = root.get_node("GameState")
	gs.commentary_voice = false
	gs.quality = 0
	gs.vibration = false
	change_scene_to_file("res://scenes/MainMenu.tscn")
	await frames(3)
	var menu: Node = current_scene
	ok(menu.duo_btn != null and not menu.duo_btn.is_visible_in_tree() and menu.pages["main"].find_child("gamepad_plus_btn",true,false)==null,"home has no duplicate Gamepad Plus entry")
	menu.tiles["settings"].pressed.emit()
	await frames(2)
	ok(menu.cur_page=="settings" and menu.duo_btn.is_visible_in_tree() and menu.duo_btn.text.strip_edges()=="Gamepad Plus","actual Ayarlar opens Gamepad Plus beside controller setting")
	var layout:Button=menu.settings_btns["kol"]
	var fps:Button=menu.settings_btns["fps"]
	ok(layout.get_parent()==menu.duo_btn.get_parent() and layout.get_global_rect().end.x<=menu.duo_btn.get_global_rect().position.x and menu.duo_btn.get_global_rect().end.y<=fps.get_global_rect().position.y,"both controller buttons fit real settings row without overlap")
	ok(layout.get_node(layout.focus_neighbor_right)==menu.duo_btn and menu.duo_btn.get_node(menu.duo_btn.focus_neighbor_left)==layout,"gamepad focus can reach Gamepad Plus right from controller layout")
	menu.duo_btn.pressed.emit()
	await frames(2)
	ok(menu.duo_panel.visible and menu.duo_go.disabled, "pair screen initially blocks")
	menu.duo_cancel.pressed.emit();await frames(2)
	ok(menu.cur_page=="settings" and not menu.duo_panel.visible and gs.two_pads==[-1,-1] and menu.duo_btn.has_focus(),"pairing Back returns Ayarlar and restores button focus")
	menu.duo_btn.pressed.emit();await frames(2)
	var k:=InputEventKey.new();k.keycode=KEY_ESCAPE;k.pressed=true;Input.parse_input_event(k)
	await frames(2)
	ok(menu.cur_page=="settings" and not menu.duo_panel.visible and menu.duo_btn.has_focus(),"physical Escape pairing Back returns Ayarlar")
	k=InputEventKey.new();k.keycode=KEY_ESCAPE;k.pressed=false;Input.parse_input_event(k)
	menu.duo_btn.pressed.emit();await frames(2)
	axis(3, JOY_AXIS_LEFT_X, 0.18); axis(7, JOY_AXIS_TRIGGER_LEFT, -1.0)
	await frames(2)
	ok(gs.two_pads==[-1,-1] and menu.duo_panel.visible, "stick drift and negative idle trigger cannot claim a seat")
	btn(3,JOY_BUTTON_B,true); await frames(2)
	ok(gs.two_pads==[3,-1] and not gs.pad_seat_ready(0) and menu.duo_panel.visible and not gs.pad_action(0,"lob"),"generic B joins without cancel or action bleed, held gate")
	btn(3,JOY_BUTTON_B,false); await frames(2)
	ok(gs.pad_seat_ready(0), "button release rearms first seat")
	axis(3,JOY_AXIS_LEFT_X,0.9); await frames(2); axis(3,JOY_AXIS_LEFT_X,0.0)
	ok(gs.two_pads==[3,-1] and menu.duo_go.disabled,"same device cannot claim both seats")
	axis(7,JOY_AXIS_LEFT_Y,-0.78); await frames(2)
	ok(gs.two_pads==[3,7] and not gs.pads_ready() and menu.duo_go.disabled and gs.pad_vector(1)==Vector2.ZERO,"second controller analog-only joins, neutral gate blocks held stick")
	axis(7,JOY_AXIS_LEFT_Y,-0.30); await frames(2)
	ok(not gs.pads_ready(),"small deflection still awaits neutral")
	axis(7,JOY_AXIS_LEFT_Y,0.1); await frames(2)
	ok(gs.pads_ready() and gs.two_pads==[3,7] and not menu.duo_go.disabled and gs.pad_vector(1)==Vector2.ZERO,"both distinct devices neutral-ready")
	menu.duo_go.pressed.emit()
	await frames(2)
	ok(gs.local_two and menu.cur_page=="teams","real selection opens existing team flow")
	# Actual existing team cards must never share focus or selection state.
	ok(menu.home_card.head.begins_with("1. OYUNCU") and menu.away_card.head.begins_with("2. OYUNCU") and menu.get_viewport().gui_get_focus_owner()==null, "production team screen labels both owned seats and has no shared focus")
	var home0: int=gs.home_team
	var away0: int=gs.away_team
	btn(3,JOY_BUTTON_DPAD_RIGHT,true);btn(7,JOY_BUTTON_DPAD_LEFT,true)
	await frames(2)
	ok(gs.home_team==Ligler.kaydir(home0,1) and gs.away_team==Ligler.kaydir(away0,-1), "simultaneous opposite D-pad moves separate teams")
	var h1:int=gs.home_team;var a1:int=gs.away_team
	btn(3,JOY_BUTTON_DPAD_RIGHT,true);btn(7,JOY_BUTTON_DPAD_LEFT,true);await frames(2)
	ok(gs.home_team==h1 and gs.away_team==a1,"held duplicate D-pad events do not cycle")
	btn(3,JOY_BUTTON_DPAD_RIGHT,false);btn(7,JOY_BUTTON_DPAD_LEFT,false);await frames(2)
	axis(7,JOY_AXIS_LEFT_X,0.18);await frames(2)
	ok(gs.home_team==h1 and gs.away_team==a1,"P2 analog drift does not change selection")
	axis(7,JOY_AXIS_LEFT_X,0.92);await frames(2)
	ok(gs.home_team==h1 and gs.away_team==Ligler.kaydir(a1,1),"P2 analog right changes only right card")
	var a2:int=gs.away_team
	axis(7,JOY_AXIS_LEFT_X,0.85);axis(7,JOY_AXIS_LEFT_X,-0.9);await frames(2)
	ok(gs.home_team==h1 and gs.away_team==a2,"analog latch requires neutral before another step")
	axis(7,JOY_AXIS_LEFT_X,0.0);await frames(2)
	axis(3,JOY_AXIS_LEFT_X,-0.91);axis(7,JOY_AXIS_LEFT_X,-0.91);await frames(2)
	ok(gs.home_team==Ligler.kaydir(h1,-1) and gs.away_team==Ligler.kaydir(a2,-1),"simultaneous generic axes each own selection")
	axis(3,JOY_AXIS_LEFT_X,0.0);axis(7,JOY_AXIS_LEFT_X,0.0);await frames(2)
	var a3:int=gs.away_team
	var hlig:int=int(Teams.list()[gs.home_team].lig)
	btn(3,JOY_BUTTON_DPAD_DOWN,true);await frames(2);btn(3,JOY_BUTTON_DPAD_DOWN,false)
	ok(int(Teams.list()[gs.home_team].lig)==posmod(hlig+1,Ligler.ligler.size()) and gs.away_team==a3,"P1 vertical D-pad selects only left league")
	var h3:int=gs.home_team
	var alig:int=int(Teams.list()[gs.away_team].lig)
	axis(7,JOY_AXIS_LEFT_Y,-0.85);await frames(2);axis(7,JOY_AXIS_LEFT_Y,0.0)
	ok(gs.home_team==h3 and int(Teams.list()[gs.away_team].lig)==posmod(alig-1,Ligler.ligler.size()),"P2 vertical analog selects own league")
	var a4:int=gs.away_team
	var hcountry:int=int(Teams.list()[gs.home_team].ulke)
	btn(3,JOY_BUTTON_RIGHT_SHOULDER,true);await frames(2);btn(3,JOY_BUTTON_RIGHT_SHOULDER,false)
	ok(int(Teams.list()[gs.home_team].ulke)==posmod(hcountry+1,Ligler.ulkeler.size()) and gs.away_team==a4,"P1 shoulder country only left side")
	var h4:int=gs.home_team
	btn(19,JOY_BUTTON_DPAD_RIGHT,true);btn(19,JOY_BUTTON_A,true);await frames(2)
	btn(19,JOY_BUTTON_DPAD_RIGHT,false);btn(19,JOY_BUTTON_A,false)
	ok(gs.home_team==h4 and gs.away_team==a4 and menu.duo_team_ready==[false,false],"third unpaired pad cannot select or confirm")
	btn(3,JOY_BUTTON_A,true);await frames(2);btn(3,JOY_BUTTON_A,false);await frames(2)
	ok(menu.cur_page=="teams" and menu.duo_team_ready==[true,false] and menu.home_card.sec.text.contains("HAZIR") and not menu.away_card.sec.disabled,"P1 confirms left only, P2 remains independent")
	btn(3,JOY_BUTTON_DPAD_RIGHT,true);btn(7,JOY_BUTTON_DPAD_RIGHT,true);await frames(2)
	btn(3,JOY_BUTTON_DPAD_RIGHT,false);btn(7,JOY_BUTTON_DPAD_RIGHT,false);await frames(2)
	ok(gs.home_team==h4 and gs.away_team==Ligler.kaydir(a4,1),"ready P1 card locked, P2 still chooses")
	btn(7,JOY_BUTTON_B,true);await frames(2);btn(7,JOY_BUTTON_B,false);await frames(2)
	ok(menu.cur_page=="teams" and menu.duo_team_ready==[true,false],"P2 B cannot undo P1 or close team screen")
	btn(3,JOY_BUTTON_B,true);await frames(2);btn(3,JOY_BUTTON_B,false);await frames(2)
	ok(menu.cur_page=="teams" and menu.duo_team_ready==[false,false],"P1 B removes only own confirmation")
	btn(3,JOY_BUTTON_A,true);await frames(2);btn(3,JOY_BUTTON_A,false);await frames(2)
	axis(7,JOY_AXIS_LEFT_Y,0.9);await frames(2)
	gs._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	menu._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	ok(menu.duo_team_ready==[false,false] and not gs.pads_ready(),"selection focus loss clears confirmation and held axes")
	axis(7,JOY_AXIS_LEFT_Y,0.0);await frames(2)
	ok(gs.pads_ready() and menu.duo_team_ready==[false,false],"focus regain neutral never auto-confirms")
	# Direct legacy start cannot bypass independent confirmations.
	menu._start_quick();await frames(3)
	ok(current_scene==menu and menu.cur_page=="teams","legacy shared start cannot bypass both readiness flags")
	btn(3,JOY_BUTTON_A,true);await frames(2);btn(3,JOY_BUTTON_A,false);await frames(2)
	btn(7,JOY_BUTTON_A,true);await frames(2)
	ok(menu.duo_team_ready==[true,true] and current_scene==menu,"both ready waits for held confirmation release")
	gs._pad_connection(7,false);await frames(2)
	ok(menu.duo_team_ready==[true,false] and current_scene==menu and not gs.pads_ready(),"disconnect invalidates only absent side, blocks match")
	btn(7,JOY_BUTTON_A,true);await frames(2)
	ok(not gs.pads_ready() and menu.duo_team_ready==[true,false],"rejoined held A cannot auto-confirm")
	btn(7,JOY_BUTTON_A,false);await frames(2)
	ok(gs.pads_ready() and menu.duo_team_ready==[true,false],"rejoin neutral must explicitly confirm again")
	btn(7,JOY_BUTTON_A,true);await frames(2)
	ok(menu.duo_team_ready==[true,true] and current_scene==menu,"second seat re-confirms, held A still blocked")
	btn(7,JOY_BUTTON_A,false)
	await frames(12)
	m=current_scene
	ok(m!=menu,"actual match starts only after both separate confirmations and neutral")
	ok(m.local_two and m.seat_player(0)!=null and m.seat_player(1)!=null and m.seat_player(0).team==0 and m.seat_player(1).team==1, "actual match has two controlled teams")
	# start genuine kickoff
	m.state="restart"; m.state_t=2.0
	btn(7,JOY_BUTTON_A,true); await frames(2); btn(7,JOY_BUTTON_A,false); await frames(2)
	ok(m.state=="restart","P2 cannot kick P1 kickoff")
	btn(3,JOY_BUTTON_A,true); await frames(2); btn(3,JOY_BUTTON_A,false); await frames(2)
	ok(m.state=="play","P1 real kickoff pass")
	m.holder=null; m.ball.position=Vector3(0,Ball.R,26); m.ball.vel=Vector3.ZERO
	m._seat_set(0,"switch_cd",10.0); m._seat_set(1,"switch_cd",10.0)
	var p: Footballer=m.seat_player(0);var q: Footballer=m.seat_player(1)
	for player in [p,q]:
		player.anim="run"; player.stun=0.0; player.vel=Vector3.ZERO
	p.position=Vector3(-18,0,-12)
	q.position=Vector3(18,0,12)
	axis(3,JOY_AXIS_LEFT_X,1.0);axis(7,JOY_AXIS_LEFT_X,-1.0)
	await frames(12)
	ok(p.vel.dot(q.vel)<-1.0 and p.vel.length()>0.5 and q.vel.length()>0.5,"simultaneous opposite analog movement")
	axis(3,JOY_AXIS_LEFT_X,0.08);axis(7,JOY_AXIS_LEFT_X,0.0)
	await frames(2)
	ok(gs.pad_vector(0)==Vector2.ZERO and gs.pad_vector(1)==Vector2.ZERO,"independent radial deadzones")
	btn(7,JOY_BUTTON_DPAD_UP,true); await frames(2)
	ok(gs.pad_vector(0)==Vector2.ZERO and gs.pad_vector(1)==Vector2.UP,"P2 D-pad only")
	btn(7,JOY_BUTTON_DPAD_UP,false); await frames(2)
	axis(19,JOY_AXIS_LEFT_X,1.0); await frames(2)
	ok(gs.pad_vector(0)==Vector2.ZERO and gs.pad_vector(1)==Vector2.ZERO,"third unpaired pad cannot move either team")
	axis(3,JOY_AXIS_LEFT_X,0.8);axis(7,JOY_AXIS_LEFT_Y,0.8);await frames(2)
	gs._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	ok(gs.pad_vector(0)==Vector2.ZERO and gs.pad_vector(1)==Vector2.ZERO and not gs.pads_ready(),"application focus loss clears held axes and requires neutral rearm")
	axis(3,JOY_AXIS_LEFT_X,0.0);axis(7,JOY_AXIS_LEFT_Y,0.0);await frames(2)
	ok(gs.pads_ready(), "both rearmed on physical neutral events after focus loss")
	var old0: Footballer=m.seat_player(0);var old1: Footballer=m.seat_player(1)
	btn(7,JOY_BUTTON_LEFT_SHOULDER,true); await frames(2); btn(7,JOY_BUTTON_LEFT_SHOULDER,false); await frames(2)
	ok(m.seat_player(0)==old0 and m.seat_player(1)!=old1,"P2 defender switching does not switch P1")
	for side in 2:
		holder_fixture(side)
		var id: int=gs.two_pads[side]
		var other: int=gs.two_pads[1-side]
		var shots: int=m.stats.shots[side]
		var passes: int=m.stats.passes[side]
		btn(other,JOY_BUTTON_A,true); await frames(2); btn(other,JOY_BUTTON_A,false); await frames(2)
		ok(m._seat_value(side,"charging")=="" and m.stats.passes[side]==passes,"other pad cannot charge possessor pass side "+str(side))
		btn(id,JOY_BUTTON_A,true); await frames(5)
		ok(m._seat_value(side,"charging")=="pass_ball","proper pad charges pass side "+str(side))
		btn(id,JOY_BUTTON_A,false); await frames(25)
		ok(m.stats.passes[side]>passes or m.last_kicker!=null and m.last_kicker.team==side,"actual pass side "+str(side))
		holder_fixture(side)
		btn(id,JOY_BUTTON_X,true); await frames(5)
		ok(m._seat_value(side,"charging")=="shoot","proper pad charges shot side "+str(side))
		btn(id,JOY_BUTTON_X,false); await frames(25)
		ok(m.stats.shots[side]>shots,"actual shot stat side "+str(side))
	# Actual gameplay with independent controllers, deterministic possession.
	holder_fixture(1)
	btn(3,JOY_BUTTON_A,true);btn(7,JOY_BUTTON_X,true);await frames(2)
	ok(not m._seat_value(0,"full_press") and not m._seat_value(1,"full_press"),"A/X on different controllers cannot form defensive chord")
	btn(3,JOY_BUTTON_A,false);btn(7,JOY_BUTTON_X,false);await frames(3)
	holder_fixture(1)
	var p0:Footballer=m.seat_player(0)
	btn(3,JOY_BUTTON_A,true);btn(3,JOY_BUTTON_X,true);await frames(3)
	ok(m._seat_value(0,"full_press") and m._seat_value(0,"def_chord_latched"),"same pad A+X activates real full defensive pressure")
	holder_fixture(0)
	var s0:int=m.stats.shots[0];var pa0:int=m.stats.passes[0]
	await frames(3)
	ok(m._seat_value(0,"charging")=="" and m.stats.shots[0]==s0 and m.stats.passes[0]==pa0,"winning possession mid chord does not pass or shoot")
	btn(3,JOY_BUTTON_A,false);await frames(3)
	ok(m._seat_value(0,"def_chord_latched") and m._seat_value(0,"charging")=="","single release does not leak remaining X")
	btn(3,JOY_BUTTON_X,false);await frames(3)
	ok(not m._seat_value(0,"def_chord_latched"),"both releases rearm normal actions")

	for digital in [false,true]:
		for left in [true,false]:
			holder_fixture(0)
			var pp:Footballer=m.seat_player(0)
			var action_axis := JOY_AXIS_TRIGGER_LEFT if left else JOY_AXIS_TRIGGER_RIGHT
			var action_btn := JOY_BUTTON_MISC1 if left else JOY_BUTTON_PADDLE1
			if digital: btn(3,action_btn,true)
			else: axis(3,action_axis,1.0)
			await frames(25)
			ok(pp.last_skill==("ballroll" if left else "stepover") and signf(pp.skill_side)==(1.0 if left else -1.0),"real "+("digital" if digital else "analog")+" distinct "+("L2 left" if left else "R2 right")+" feint animation")
			pp.skill_dur=0.0;pp.anim="run";pp.skill_cd=1.0
			await frames(2)
			ok(pp.shield_t>0.0 and pp.evade_t>0.0,"held "+("L2" if left else "R2")+" protects possessed ball")
			if digital: btn(3,action_btn,false)
			else: axis(3,action_axis,0.5)
			await frames(3)
			if not digital:
				ok(not gs.pad_action(0,"finesse" if left else "right_trigger") and is_zero_approx(gs._axis_delta(3,action_axis,0.5)),"actual Android 0.5 trigger idle is released and neutral")
				axis(3,action_axis,0.0);await frames(2)
	# Near simultaneous R2 then X: ground special real chip shot.
	holder_fixture(0)
	p0=m.seat_player(0);p0.position=Vector3(m.dir_of(0)*(m.HX-15.0),0,0)
	m.ball.position=p0.position+p0.forward()*0.5+Vector3(0,Ball.R,0)
	var before_special: int=m.stats.shots[0]
	axis(3,JOY_AXIS_TRIGGER_RIGHT,1.0);await frames(3)
	btn(3,JOY_BUTTON_X,true);await frames(3)
	ok(m.stats.shots[0]==before_special+1 and p0.kick_kind=="chip" and not p0.in_skill(),"R2+X actual ground chip, no R2 feint or normal shot double-fire")
	btn(3,JOY_BUTTON_X,false);await frames(3);axis(3,JOY_AXIS_TRIGGER_RIGHT,0.0);await frames(4)
	ok(m.stats.shots[0]==before_special+1 and not m._seat_value(0,"special_chord_latched"),"special chord release does not fire another shot")
	# Airborne reachable back-facing ball has real bicycle animation/shot physics.
	holder_fixture(0)
	p0=m.seat_player(0);p0.position=Vector3(m.dir_of(0)*(m.HX-15.0),0,0)
	p0.facing=atan2(-m.dir_of(0),0.0)
	m.ball.position=p0.position+p0.forward()*0.5+Vector3(0,1.35,0)
	before_special=m.stats.shots[0]
	axis(3,JOY_AXIS_TRIGGER_RIGHT,1.0);btn(3,JOY_BUTTON_X,true);await frames(2)
	ok(m.stats.shots[0]==before_special+1 and p0.kick_kind=="bicycle","R2+X reachable high ball back-facing actual bicycle shot")
	axis(3,JOY_AXIS_TRIGGER_RIGHT,0.0);btn(3,JOY_BUTTON_X,false);await frames(4)
	holder_fixture(0)
	before_special=m.stats.shots[0]
	axis(3,JOY_AXIS_TRIGGER_RIGHT,1.0);btn(3,JOY_BUTTON_X,true);await frames(3)
	ok(m.stats.shots[0]==before_special and m._seat_value(0,"charging")=="","special shot outside reachable scoring context blocked, no ordinary X")
	axis(3,JOY_AXIS_TRIGGER_RIGHT,0.0);btn(3,JOY_BUTTON_X,false);await frames(4)
	# disconnect while stick held; clock must freeze, reconnect different ID
	axis(7,JOY_AXIS_LEFT_X,0.9); await frames(3)
	gs._pad_connection(7,false)
	await frames(3)
	var clock: float=m.game_time
	await frames(15)
	ok(gs.two_pads==[3,-1] and not gs.pads_ready() and gs.pad_vector(1)==Vector2.ZERO and is_equal_approx(m.game_time,clock) and m.hud.duo_wait.visible,"unplug clears held input and freezes match")
	btn(3,JOY_BUTTON_START,true);btn(3,JOY_BUTTON_START,false);await frames(2)
	ok(gs.two_pads==[3,-1],"already assigned device cannot re-pair missing seat")
	axis(12,JOY_AXIS_RIGHT_X,-0.85);await frames(2)
	ok(gs.two_pads==[3,12] and not gs.pads_ready() and m.hud.duo_wait.visible and is_equal_approx(m.game_time,clock),"new generic axis claims vacant seat but remains paused while held")
	axis(12,JOY_AXIS_RIGHT_X,0.0);await frames(3)
	ok(gs.two_pads==[3,12] and gs.pads_ready() and not m.hud.duo_wait.visible and m.game_time>clock,"new device ID rearmed and resumes second seat")
	# call genuine goal detection by moving ball over actual goal line
	m.state="play"
	m.holder=null
	var goal_side:=1
	var old_score:int=m.score[goal_side]
	m.ball.position=Vector3(m.dir_of(goal_side)*(m.HX+1.0),Ball.R,0)
	m.ball.vel=Vector3.ZERO
	m.kick_lock=0.0
	await frames(3)
	ok(m.score[goal_side]==old_score+1,"actual goal boundary increments P2 score")
	m.state="play"
	btn(12,JOY_BUTTON_START,true);await frames(2);btn(12,JOY_BUTTON_START,false)
	ok(paused and m.hud.pause_panel.visible,"P2 pause menu via actual device event")
	m.quit_to_menu()
	await frames(6)
	ok(current_scene!=m and not gs.local_two and gs.two_pads==[-1,-1],"exit clears local pairing, returns normal menu")
	menu=current_scene
	menu.tiles["quick"].pressed.emit();await frames(2)
	ok(menu.cur_page=="teams" and not gs.local_two and menu.home_card.head=="EV SAHİBİ (SEN)" and menu.away_card.head=="DEPLASMAN (CPU)" and menu.duo_team_start.has_focus() and not menu.duo_team_start.disabled and menu.home_card.fprev.visible,"normal quick match restores original focused home/CPU team controls")
	var normal_away:int=gs.away_team
	var normal_home:int=gs.home_team
	menu.home_card.next.pressed.emit();await frames(2)
	ok(gs.home_team==Ligler.kaydir(normal_home,1) and gs.away_team==normal_away,"normal touch team card remains functional")
	menu.duo_team_start.pressed.emit();await frames(2)
	ok(menu.cur_page=="forma","normal quick match continues to original uniform screen")
	menu.show_page("main");menu.tiles["settings"].pressed.emit();await frames(2);menu.duo_btn.pressed.emit();await frames(2)
	btn(3,JOY_BUTTON_A,true);btn(3,JOY_BUTTON_A,false);await frames(2)
	btn(7,JOY_BUTTON_A,true);btn(7,JOY_BUTTON_A,false);await frames(2)
	menu.duo_go.pressed.emit();await frames(2)
	btn(7,JOY_BUTTON_BACK,true);await frames(2);btn(7,JOY_BUTTON_BACK,false)
	ok(menu.cur_page=="teams" and gs.local_two,"P2 Select cannot leave P1 selection")
	btn(3,JOY_BUTTON_BACK,true);await frames(2);btn(3,JOY_BUTTON_BACK,false)
	ok(menu.cur_page=="settings" and not gs.local_two and gs.two_pads==[-1,-1] and menu.duo_btn.has_focus(),"P1 explicit Select returns Ayarlar and clears pair")
	menu.duo_btn.pressed.emit();await frames(2)
	btn(3,JOY_BUTTON_A,true);btn(3,JOY_BUTTON_A,false);await frames(2)
	btn(7,JOY_BUTTON_A,true);btn(7,JOY_BUTTON_A,false);await frames(2)
	menu.duo_go.pressed.emit();await frames(2)
	menu.duo_team_back.pressed.emit();await frames(2)
	ok(menu.cur_page=="settings" and not gs.local_two and gs.two_pads==[-1,-1] and menu.duo_btn.has_focus(),"touch team-selection Back restores Ayarlar")
	if errors.is_empty():
		print("DUAL GAMEPAD VALIDATION OK")
		quit(0)
	else:
		printerr(errors)
		quit(1)
