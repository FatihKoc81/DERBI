extends SceneTree
# Opt-in engine --script test only. Actual native Android InputReader events
# drive production match action logic; deterministic possession/ball position
# isolates each skill/shot. Normal MainMenu/Match game entry is unmodified.
var m: Node
var gs: Node
var errors: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func ok(c: bool, title: String) -> void:
	if c: print("NATIVE MATCH FIXTURE PASS ", title)
	else:
		errors.append(title)
		printerr("NATIVE MATCH FIXTURE FAIL ", title)

func step() -> void:
	await physics_frame
	m._human_update(1.0/60.0)
	m._haz_adim(1.0/60.0)
	await process_frame

func until(label: String, fn: Callable, count: int = 420) -> bool:
	for i in count:
		await step()
		if fn.call(): return true
	ok(false,"timeout "+label)
	return false

func setup(kind: String) -> Footballer:
	var p:Footballer = m.controlled
	for q in m.players:
		q.stun=0.0; q.vel=Vector3.ZERO; q.anim="run"; q.touch_cd=0.0
		q.skill_cd=0.0; q.skill_dur=0.0; q.skill_ist=0.0; q.shield_t=0.0; q.evade_t=0.0
		q.tackle_cd=0.0
		q.position=Vector3(-34.0 if q.team==0 else 34.0,0,-29.0+4.0*q.slot.y)
	p.position=Vector3(-10,0,0)
	p.facing=atan2(m.dir_of(0),0.0)
	m._set_controlled(p)
	m.state="play"; m.state_t=5.0; m.holder=p; m.last_touch=p; m.pass_target=null
	m.kick_lock=0.0; m.haz.clear(); m.charging=""; m.charge=0.0; m.buffered=""; m.buffered_t=0.0
	m.def_chord_latched=false; m.special_chord_latched=false; m.trigger_wait=-1.0
	m.recv_auto=false; m.recv_free=false; m.slide_wait=-1.0; m.switch_cd=10.0
	var mate:Footballer=null
	for q in m.teams[0]:
		if q!=p and q.role!="GK": mate=q; break
	if mate: mate.position=p.position+p.forward()*8.0+Vector3(0,0,1.0)
	if kind=="cross":
		p.position=Vector3(m.dir_of(0)*34.0,0,21.0)
		if mate: mate.position=Vector3(m.dir_of(0)*42.0,0,0)
	elif kind in ["shot","chip","bicycle"]:
		p.position=Vector3(m.dir_of(0)*(m.HX-15.0),0,0)
	elif kind=="defense" or kind=="switch":
		var other:Footballer=null
		for q in m.teams[1]:
			if q.role!="GK": other=q; break
		other.position=p.position+Vector3(8,0,0)
		other.facing=atan2(-m.dir_of(0),0.0)
		m.holder=other; m.last_touch=other
	if kind=="bicycle": p.facing=atan2(-m.dir_of(0),0.0)
	var owner:Footballer=m.holder
	m.ball.position=owner.position+owner.forward()*0.5+Vector3(0,1.35 if kind=="bicycle" else Ball.R,0)
	m.ball.vel=Vector3.ZERO
	return p

func ready(stage: String) -> void:
	print("NATIVE MATCH FIXTURE READY "+stage)

func _run() -> void:
	gs=root.get_node("GameState")
	gs.demo=false; gs.local_two=false; gs.human_side=0; gs.match_kind="friendly"
	gs.commentary_voice=false; gs.vibration=false; gs.quality=0
	gs.pad_layout=0; gs.setup_input()
	change_scene_to_file("res://scenes/Match.tscn")
	for i in 10:
		await physics_frame; await process_frame
	m=current_scene
	m.set_physics_process(false)
	if m.controlled==null:
		for p in m.teams[0]:
			if p.role!="GK": m._set_controlled(p); break
	ok(m.controlled!=null and not Input.get_connected_joypads().is_empty(),"real native controller and actual match")
	for stage in ["pass_ball","through_ball","lob","shoot"]:
		var p:=setup("cross" if stage=="lob" else ("shot" if stage=="shoot" else "pass"))
		var passes:int=m.stats.passes[0]
		var shots:int=m.stats.shots[0]
		ready(stage)
		await until(stage+" action",func(): return m.stats.shots[0]>shots if stage=="shoot" else m.stats.passes[0]>passes)
		ok(m.stats.shots[0]==shots+1 if stage=="shoot" else m.stats.passes[0]==passes+1,"actual "+stage)
		if stage=="lob":ok(m.ball.vel.y>0.5,"real lofted cross trajectory")
		await until(stage+" released",func(): return not Input.is_action_pressed(stage))
	var p:=setup("defense")
	var s:int=m.stats.shots[0]; var pa:int=m.stats.passes[0]
	ready("defensive_chord")
	await until("same physical A+X",func(): return m.full_press)
	ok(m.full_press and m.def_chord_latched and m.charging=="","real A+X defensive pressure")
	# Winning the ball while the pad stays held must not leak a pass/shot.
	m.holder=p; m.last_touch=p; m.ball.position=p.position+p.forward()*0.5+Vector3(0,Ball.R,0)
	await until("both defensive buttons released",func(): return not m.def_chord_latched)
	ok(m.stats.shots[0]==s and m.stats.passes[0]==pa and m.charging=="","chord release no stuck or unintended action")
	for left in [true,false]:
		p=setup("skill")
		var stage: String="left_feint" if left else "right_feint"
		ready(stage)
		await until(stage,func(): return p.skill_dur>0.0)
		ok(p.last_skill==("ballroll" if left else "stepover") and signf(p.skill_side)==(1.0 if left else -1.0),"actual "+stage+" animation and direction")
		p.skill_dur=0.0; p.anim="run"; p.skill_cd=1.0
		await until(stage+" held protection",func():return p.shield_t>0.0 and p.evade_t>0.0,100)
		ok(p.shield_t>0.0 and p.evade_t>0.0,"actual held trigger protection")
		await until(stage+" release",func():return not Input.is_action_pressed("finesse" if left else "right_trigger"))
	for stage in ["chip","bicycle"]:
		p=setup(stage); s=m.stats.shots[0]
		ready("special_"+stage)
		await until("special "+stage,func():return m.stats.shots[0]>s)
		ok(p.kick_kind==stage and not p.in_skill() and m.ball.vel.length()>5.0,"actual special "+stage+" animation and shot velocity")
		await until(stage+" release",func():return not m.special_chord_latched)
		ok(m.stats.shots[0]==s+1 and m.charging=="","special "+stage+" no double shot")
	if errors.is_empty():
		print("NATIVE MATCH CHORDS ALL PASS")
		quit(0)
	else:
		printerr(errors);quit(1)
