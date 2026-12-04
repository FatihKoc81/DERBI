class_name Footballer
extends Node3D
## Prosedürel futbolcu: eklemli gövde, forma, numara ve poz fonksiyonu (tekrar için saf).

const SKINS := [Color(0.93, 0.76, 0.62), Color(0.82, 0.62, 0.46), Color(0.68, 0.48, 0.33), Color(0.5, 0.34, 0.23), Color(0.33, 0.22, 0.15)]
const HAIRS := [Color(0.05, 0.04, 0.03), Color(0.22, 0.13, 0.07), Color(0.42, 0.28, 0.14), Color(0.75, 0.6, 0.35), Color(0.12, 0.1, 0.09)]

var team := 0
var index := 0
var role := "MID"
var pname := ""
var number := 1
var stats: Dictionary = {}
var slot := Vector2.ZERO
var vel := Vector3.ZERO
var facing := 0.0
var stamina := 1.0
var anim := "run"           # run, kick, slide, dive, celebrate, throw, fall, header
var anim_t := 0.0
var anim_side := 1.0
var phase := 0.0
var stun := 0.0
var touch_cd := 0.0
var tackle_cd := 0.0
var think_t := 0.0
var lean := Vector2.ZERO          # x: yana yatma (dönüş), y: öne eğilme (ivme)
var _prev_facing := 0.0
var _prev_speed := 0.0
var blob: MeshInstance3D
var marker: MeshInstance3D
var name_lbl: Label3D
var ring: MeshInstance3D

var _body: Node3D
var _hips: Node3D
var _torso: Node3D
var _head: Node3D
var _thigh := [null, null]
var _shin := [null, null]
var _arm := [null, null]
var _fore := [null, null]

static var _mesh_cache := {}
static var _mat_cache := {}

static func _mat(c: Color, rough := 0.75) -> StandardMaterial3D:
	var key := "%s|%.2f" % [c.to_html(), rough]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	_mat_cache[key] = m
	return m

static func _capsule(r: float, h: float) -> CapsuleMesh:
	var key := "c%.3f_%.3f" % [r, h]
	if not _mesh_cache.has(key):
		var m := CapsuleMesh.new()
		m.radius = r
		m.height = h
		m.radial_segments = 10
		m.rings = 4
		_mesh_cache[key] = m
	return _mesh_cache[key]

static func _sphere(r: float) -> SphereMesh:
	var key := "s%.3f" % r
	if not _mesh_cache.has(key):
		var m := SphereMesh.new()
		m.radius = r
		m.height = r * 2.0
		m.radial_segments = 12
		m.rings = 6
		_mesh_cache[key] = m
	return _mesh_cache[key]

static func _boxm(s: Vector3) -> BoxMesh:
	var key := "b%s" % s
	if not _mesh_cache.has(key):
		var m := BoxMesh.new()
		m.size = s
		_mesh_cache[key] = m
	return _mesh_cache[key]

func _part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scl
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n

func setup(t: int, i: int, data: Dictionary, kit: Dictionary, keeper_kit: Dictionary) -> void:
	team = t
	index = i
	role = data.role
	pname = data.name
	number = data.number
	stats = data.stats
	slot = data.slot
	var k := keeper_kit if role == "GK" else kit
	var shirt := _mat(k.shirt, 0.6)
	var trim := _mat(k.trim, 0.6)
	var shorts := _mat(k.shorts, 0.65)
	var socks := _mat(k.socks, 0.7)
	var skin := _mat(SKINS[int(data.skin) % SKINS.size()], 0.7)
	var hair := _mat(HAIRS[int(data.hair) % HAIRS.size()], 0.9)
	var boot := _mat(Color(0.04, 0.04, 0.05) if i % 3 else Color(0.9, 0.9, 0.92), 0.4)
	var glove := _mat(Color(0.95, 0.95, 0.9), 0.6)

	_body = _pivot(self, Vector3.ZERO)
	_hips = _pivot(_body, Vector3(0, 0.95, 0))
	_part(_hips, _capsule(0.17, 0.42), Vector3(0, -0.02, 0), shorts, Vector3(1.25, 0.62, 0.95))
	_torso = _pivot(_hips, Vector3(0, 0.05, 0))
	_part(_torso, _capsule(0.19, 0.62), Vector3(0, 0.27, 0), shirt, Vector3(1.32, 1.0, 0.82))
	_part(_torso, _capsule(0.17, 0.36), Vector3(0, 0.08, 0), shirt, Vector3(1.18, 1.0, 0.8))   # bel
	for sd in [-1.0, 1.0]:
		_part(_torso, _sphere(0.1), Vector3(sd * 0.2, 0.47, 0), shirt, Vector3(1.0, 0.8, 0.95))   # omuz
		_part(_torso, _boxm(Vector3(0.03, 0.5, 0.05)), Vector3(sd * 0.245, 0.25, 0.02), trim)    # yan şerit
	_part(_torso, _boxm(Vector3(0.32, 0.03, 0.05)), Vector3(0, 0.52, 0.12), trim)  # yaka
	_part(_torso, _capsule(0.055, 0.14), Vector3(0, 0.6, 0), skin)  # boyun
	_head = _pivot(_torso, Vector3(0, 0.74, 0))
	_part(_head, _sphere(0.115), Vector3.ZERO, skin, Vector3(0.92, 1.05, 1.0))
	var style := int(data.hair) % 3 if i % 4 != 3 else 3
	match style:
		0: _part(_head, _sphere(0.118), Vector3(0, 0.035, -0.015), hair, Vector3(0.95, 0.82, 1.0))
		1: _part(_head, _sphere(0.12), Vector3(0, 0.05, -0.02), hair, Vector3(0.98, 0.9, 1.05))
		2:
			_part(_head, _sphere(0.12), Vector3(0, 0.04, -0.02), hair, Vector3(0.97, 0.85, 1.02))
			_part(_head, _sphere(0.09), Vector3(0, -0.02, -0.08), hair, Vector3(1.1, 1.0, 0.7))
		_: pass  # kazıtılmış
	_part(_head, _boxm(Vector3(0.12, 0.018, 0.02)), Vector3(0, 0.025, 0.105), hair)  # kaşlar
	var num := Label3D.new()
	num.text = str(number)
	num.font_size = 72
	num.pixel_size = 0.0035
	num.outline_size = 10
	num.outline_modulate = Color(k.trim.r * 0.4, k.trim.g * 0.4, k.trim.b * 0.4)
	num.modulate = k.trim
	num.position = Vector3(0, 0.3, -0.165)
	num.rotation.y = PI
	num.double_sided = false
	num.visible = role != "REF"
	_torso.add_child(num)
	for s in 2:
		var side := -1.0 if s == 0 else 1.0
		var th := _pivot(_hips, Vector3(side * 0.1, -0.05, 0))
		_part(th, _capsule(0.085, 0.24), Vector3(0, -0.08, 0), shorts, Vector3(1.05, 1, 1.05))
		_part(th, _capsule(0.075, 0.42), Vector3(0, -0.24, 0), skin)
		var sh := _pivot(th, Vector3(0, -0.44, 0))
		_part(sh, _capsule(0.068, 0.44), Vector3(0, -0.22, 0), socks)
		_part(sh, _capsule(0.072, 0.08), Vector3(0, -0.04, 0), trim)  # tozluk bandı
		_part(sh, _boxm(Vector3(0.1, 0.07, 0.25)), Vector3(0, -0.45, 0.05), boot)
		_thigh[s] = th
		_shin[s] = sh
		var ar := _pivot(_torso, Vector3(side * 0.25, 0.47, 0))
		_part(ar, _capsule(0.058, 0.3), Vector3(0, -0.12, 0), shirt)
		_part(ar, _capsule(0.062, 0.07), Vector3(0, -0.24, 0), trim)  # manşet
		var fo := _pivot(ar, Vector3(0, -0.27, 0))
		_part(fo, _capsule(0.047, 0.27), Vector3(0, -0.12, 0), skin if role != "GK" else shirt)
		_part(fo, _sphere(0.05), Vector3(0, -0.27, 0), glove if role == "GK" else skin)
		_arm[s] = ar
		_fore[s] = fo
	blob = MeshInstance3D.new()
	var bp := PlaneMesh.new()
	bp.size = Vector2(1.1, 1.1)
	blob.mesh = bp
	blob.position.y = 0.015
	blob.material_override = _blob_mat()
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(blob)
	ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.5
	tm.outer_radius = 0.6
	ring.mesh = tm
	ring.position.y = 0.03
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.97, 0.98, 1.0)
	rm.emission_enabled = true
	rm.emission = Color(0.9, 0.95, 1.0)
	rm.emission_energy_multiplier = 0.8
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = rm
	ring.visible = false
	add_child(ring)
	marker = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.22
	cm.bottom_radius = 0.0
	cm.height = 0.36
	cm.radial_segments = 3
	marker.mesh = cm
	marker.position.y = 2.3
	var mk := StandardMaterial3D.new()
	mk.albedo_color = Color(0.15, 0.95, 0.8)
	mk.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mk.no_depth_test = true
	marker.material_override = mk
	name_lbl = Label3D.new()
	name_lbl.text = pname
	name_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_lbl.fixed_size = true
	name_lbl.pixel_size = 0.00055
	name_lbl.font_size = 30
	name_lbl.outline_size = 8
	name_lbl.outline_modulate = Color(0, 0, 0, 0.7)
	name_lbl.no_depth_test = true
	name_lbl.position.y = 2.72
	name_lbl.visible = false
	add_child(name_lbl)
	marker.visible = false
	add_child(marker)

static var _blob: ShaderMaterial
static func _blob_mat() -> ShaderMaterial:
	if _blob == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;
void fragment(){
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.0);
	ALPHA = (1.0 - smoothstep(0.25, 1.0, d)) * 0.42;
}
"""
		_blob = ShaderMaterial.new()
		_blob.shader = sh
	return _blob

func set_controlled(on: bool) -> void:
	ring.visible = on
	marker.visible = on

func forward() -> Vector3:
	return Vector3(sin(facing), 0.0, cos(facing))

func stat(k: String) -> float:
	return float(stats.get(k, 70.0)) / 100.0

func play(a: String, side := 1.0) -> void:
	anim = a
	anim_t = 0.0
	anim_side = side

func busy() -> bool:
	return stun > 0.0 or (anim in ["slide", "dive", "fall", "throw"] and anim_t < anim_length(anim))

static func anim_length(a: String) -> float:
	match a:
		"kick": return 0.38
		"header": return 0.4
		"slide": return 0.85
		"dive": return 1.1
		"fall": return 1.2
		"throw": return 0.6
		"celebrate": return 99.0
	return 0.0

func turn_toward(dir: Vector3, rate: float, delta: float) -> void:
	if dir.length_squared() < 0.0001:
		return
	var target := atan2(dir.x, dir.z)
	var diff := wrapf(target - facing, -PI, PI)
	facing += clampf(diff, -rate * delta, rate * delta)

func tick(delta: float) -> void:
	anim_t += delta
	stun = maxf(0.0, stun - delta)
	touch_cd = maxf(0.0, touch_cd - delta)
	tackle_cd = maxf(0.0, tackle_cd - delta)
	var spd := Vector2(vel.x, vel.z).length()
	phase += delta * (2.0 + spd * 1.35)
	if delta > 0.0:
		var turn := wrapf(facing - _prev_facing, -PI, PI) / delta
		var accel := (spd - _prev_speed) / delta
		lean.x = lerpf(lean.x, clampf(-turn * spd * 0.012, -0.32, 0.32), 1.0 - exp(-10.0 * delta))
		lean.y = lerpf(lean.y, clampf(accel * 0.02, -0.18, 0.2), 1.0 - exp(-6.0 * delta))
	_prev_facing = facing
	_prev_speed = spd
	if anim != "run" and anim != "celebrate" and anim_t >= anim_length(anim):
		anim = "run"
	rotation.y = facing
	apply_pose(anim, anim_t, phase, spd, anim_side, lean)
	if marker.visible:
		marker.rotation.y += delta * 3.0
		marker.position.y = 2.3 + sin(phase * 0.6) * 0.05

func pose_state() -> Array:
	return [anim, anim_t, phase, Vector2(vel.x, vel.z).length(), anim_side, lean]

## Saf poz: aynı girişle aynı duruş (tekrar oynatımı bunu kullanır).
func apply_pose(a: String, t: float, ph: float, spd: float, side: float, ln := Vector2.ZERO) -> void:
	var run := clampf(spd / 8.0, 0.0, 1.4)
	var s := sin(ph)
	var c := cos(ph)
	var bob := absf(s) * 0.05 * run
	_body.position = Vector3(0, bob, 0)
	_body.rotation = Vector3(ln.y * 0.6, 0, ln.x)
	# Koşuda gövde kıvrımı (omuzlar kalçaya ters döner), durunca nefes alma
	_hips.rotation = Vector3(0, s * 0.12 * run, 0)
	_torso.rotation = Vector3(0.12 * run + ln.y + 0.03 * sin(ph * 0.5 + 1.0) * (1.0 - run), -s * 0.2 * run, 0)
	_head.rotation = Vector3(-0.08 * run, 0, 0)
	var swing := 0.75 * run
	var th0 := -s * swing
	var th1 := s * swing
	_thigh[0].rotation = Vector3(th0, 0, 0)
	_thigh[1].rotation = Vector3(th1, 0, 0)
	_shin[0].rotation = Vector3(maxf(0.0, c) * 1.3 * run + 0.05, 0, 0)
	_shin[1].rotation = Vector3(maxf(0.0, -c) * 1.3 * run + 0.05, 0, 0)
	_arm[0].rotation = Vector3(s * 0.8 * run, 0, -0.12)
	_arm[1].rotation = Vector3(-s * 0.8 * run, 0, 0.12)
	_fore[0].rotation = Vector3(-0.5 - 0.6 * run, 0, 0)
	_fore[1].rotation = Vector3(-0.5 - 0.6 * run, 0, 0)
	match a:
		"kick", "throw":
			var k := clampf(t / anim_length(a), 0.0, 1.0)
			if a == "throw":
				var arm := lerpf(2.8, -0.6, k)
				_arm[0].rotation = Vector3(-arm, 0, -0.1)
				_arm[1].rotation = Vector3(-arm, 0, 0.1)
				_fore[0].rotation = Vector3(-0.4, 0, 0)
				_fore[1].rotation = Vector3(-0.4, 0, 0)
				_torso.rotation.x = lerpf(-0.25, 0.3, k)
			else:
				var leg := 1 if side > 0 else 0
				var back := sin(k * PI)
				var swing_k := lerpf(0.9, -1.4, smoothstep(0.25, 0.75, k))
				_thigh[leg].rotation = Vector3(swing_k, 0, 0)
				_shin[leg].rotation = Vector3(maxf(0.0, 1.4 - k * 2.2), 0, 0)
				_thigh[1 - leg].rotation = Vector3(-0.15, 0, 0)
				_arm[1 - leg].rotation = Vector3(-0.6 * back, 0, (0.9 if leg == 1 else -0.9) * back)
				_torso.rotation.x = -0.15 * back
		"header":
			var k := clampf(t / 0.4, 0.0, 1.0)
			_body.position.y = sin(k * PI) * 0.45
			_torso.rotation.x = lerpf(-0.4, 0.5, k)
			_arm[0].rotation = Vector3(-0.6, 0, -0.5)
			_arm[1].rotation = Vector3(-0.6, 0, 0.5)
		"slide":
			var k := clampf(t / 0.85, 0.0, 1.0)
			var down := smoothstep(0.0, 0.2, k) * (1.0 - smoothstep(0.75, 1.0, k))
			_body.position.y = -0.62 * down
			_body.rotation.x = -1.05 * down
			_thigh[1].rotation = Vector3(-1.5 * down, 0, 0)
			_shin[1].rotation = Vector3(0.1, 0, 0)
			_thigh[0].rotation = Vector3(-0.6 * down, 0, 0)
			_shin[0].rotation = Vector3(1.6 * down, 0, 0)
			_arm[0].rotation = Vector3(-0.5 * down, 0, -1.0 * down)
			_arm[1].rotation = Vector3(0.6 * down, 0, 0.6 * down)
		"dive":
			var k := clampf(t / 1.1, 0.0, 1.0)
			var up := smoothstep(0.0, 0.25, k)
			var fall := 1.0 - smoothstep(0.65, 1.0, k)
			_body.rotation.z = -side * 1.35 * up
			_body.position.y = 0.55 * sin(clampf(k * 1.6, 0.0, 1.0) * PI) * fall
			_arm[0].rotation = Vector3(-2.9 * up, 0, -0.2)
			_arm[1].rotation = Vector3(-2.9 * up, 0, 0.2)
			_fore[0].rotation = Vector3.ZERO
			_fore[1].rotation = Vector3.ZERO
			_thigh[0].rotation = Vector3(0.2, 0, -0.3 * up)
			_thigh[1].rotation = Vector3(-0.2, 0, 0.3 * up)
		"fall":
			var k := clampf(t / 1.2, 0.0, 1.0)
			var down := smoothstep(0.0, 0.3, k) * (1.0 - smoothstep(0.75, 1.0, k))
			_body.rotation.x = 1.3 * down
			_body.position.y = -0.25 * down
			_arm[0].rotation = Vector3(-1.4 * down, 0, -0.3)
			_arm[1].rotation = Vector3(-1.4 * down, 0, 0.3)
		"celebrate":
			var j := absf(sin(t * 7.0))
			_body.position.y = j * 0.25
			_arm[0].rotation = Vector3(-2.7 + sin(t * 9.0) * 0.3, 0, -0.5)
			_arm[1].rotation = Vector3(-2.7 - sin(t * 9.0) * 0.3, 0, 0.5)
			_fore[0].rotation = Vector3(-0.2, 0, 0)
			_fore[1].rotation = Vector3(-0.2, 0, 0)
			_torso.rotation.x = -0.25
