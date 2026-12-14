class_name PlayerModel
extends Node3D
## İskeletli prosedürel futbolcu: tek parça deri ağı (saç stili + ayrıntı düzeyine göre önbellekli ArrayMesh),
## forma/ten/saç şader parametreleri ve saf poz fonksiyonu (aynı girişle aynı duruş; tekrar oynatımı bunu kullanır).
## Model +Z yönüne bakar, sol tarafı +X'tir.

const B_ROOT := 0
const B_HIPS := 1
const B_SPINE := 2
const B_CHEST := 3
const B_NECK := 4
const B_HEAD := 5
const B_UARM_L := 6
const B_FARM_L := 7
const B_HAND_L := 8
const B_UARM_R := 9
const B_FARM_R := 10
const B_HAND_R := 11
const B_THIGH_L := 12
const B_SHIN_L := 13
const B_FOOT_L := 14
const B_THIGH_R := 15
const B_SHIN_R := 16
const B_FOOT_R := 17
const B_COUNT := 18

const BONE_NAMES := ["root", "hips", "spine", "chest", "neck", "head", "uarm_l", "farm_l", "hand_l", "uarm_r", "farm_r", "hand_r",
	"thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r"]
const BONE_PARENT := [-1, 0, 1, 2, 3, 4, 3, 6, 7, 3, 9, 10, 1, 12, 13, 1, 15, 16]
const BONE_OFS := [
	Vector3(0, 0, 0), Vector3(0, 0.98, 0), Vector3(0, 0.11, 0), Vector3(0, 0.19, 0), Vector3(0, 0.23, 0), Vector3(0, 0.09, 0.01),
	Vector3(0.205, 0.18, -0.01), Vector3(0, -0.29, 0), Vector3(0, -0.26, 0),
	Vector3(-0.205, 0.18, -0.01), Vector3(0, -0.29, 0), Vector3(0, -0.26, 0),
	Vector3(0.095, -0.07, 0), Vector3(0, -0.43, 0), Vector3(0, -0.41, 0),
	Vector3(-0.095, -0.07, 0), Vector3(0, -0.43, 0), Vector3(0, -0.41, 0),
]
const L_THIGH := 0.43
const L_SHIN := 0.41
const LEG := 0.84

# Bölge kimlikleri (şaderdeki ile aynı)
const R_SKIN := 0
const R_SHIRT := 1
const R_TRIM := 2
const R_SHORTS := 3
const R_SOCKS := 4
const R_BAND := 5
const R_BOOTS := 6
const R_HAIR := 7
const R_HANDS := 8
const R_ARMS := 9
const R_FACE := 10
const R_SLEEVE := 12

const SKINS := [Color(0.96, 0.8, 0.66), Color(0.88, 0.69, 0.53), Color(0.78, 0.57, 0.41), Color(0.62, 0.43, 0.29), Color(0.45, 0.3, 0.2), Color(0.3, 0.2, 0.13)]
const HAIR_COLORS := [Color(0.04, 0.035, 0.03), Color(0.16, 0.1, 0.06), Color(0.33, 0.21, 0.11), Color(0.62, 0.47, 0.26), Color(0.42, 0.18, 0.08), Color(0.5, 0.5, 0.5)]
const HAIR_STYLES := 6          # 0 kısa, 1 kazıtılmış, 2 hacimli, 3 kıvırcık, 4 uzun, 5 kel
const HAIRLINES := [Vector3(0.77, 0.47, 0.27), Vector3(0.77, 0.47, 0.27), Vector3(0.79, 0.47, 0.27), Vector3(0.76, 0.44, 0.22), Vector3(0.78, 0.3, -0.4), Vector3(2, 2, 2)]

const ST_NONE := 0
const ST_JOCKEY := 1
const ST_GK := 2
const ST_HOLD := 3

static var _meshes := {}
static var _skin: Skin
static var _shader: Shader
static var _vc := 0

var skel: Skeleton3D
var mesh_inst: MeshInstance3D
var mat: ShaderMaterial
var hair_style := 0
var hip_off := Vector3.ZERO
var _r := PackedVector3Array()
var _rest_hips: Vector3 = BONE_OFS[B_HIPS]

# ------------------------------------------------------------------ kurulum
func build(look: Dictionary, kit: Dictionary, lod := 0, shadows := true) -> void:
	hair_style = clampi(int(look.get("hair_style", 0)), 0, HAIR_STYLES - 1)
	skel = Skeleton3D.new()
	for i in B_COUNT:
		skel.add_bone(BONE_NAMES[i])
	for i in B_COUNT:
		if BONE_PARENT[i] >= 0:
			skel.set_bone_parent(i, BONE_PARENT[i])
		skel.set_bone_rest(i, Transform3D(Basis(), BONE_OFS[i]))
	skel.reset_bone_poses()
	add_child(skel)
	mesh_inst = MeshInstance3D.new()
	mesh_inst.mesh = get_mesh(hair_style, lod)
	mesh_inst.skin = get_skin()
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skel.add_child(mesh_inst)
	mesh_inst.skeleton = NodePath("..")
	mat = ShaderMaterial.new()
	mat.shader = get_shader()
	mesh_inst.material_override = mat
	_r.resize(B_COUNT)
	set_kit(kit)
	set_look(look)
	pose("run", 0.0, 0.0, 0.0, 1.0, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, 0)

func set_kit(k: Dictionary) -> void:
	mat.set_shader_parameter("shirt_a", k.get("shirt", Color(0.1, 0.2, 0.7)))
	mat.set_shader_parameter("shirt_b", k.get("shirt2", k.get("trim", Color.WHITE)))
	mat.set_shader_parameter("pattern", int(k.get("pattern", 0)))
	mat.set_shader_parameter("trim", k.get("trim", Color.WHITE))
	mat.set_shader_parameter("shorts_c", k.get("shorts", Color(0.1, 0.1, 0.1)))
	mat.set_shader_parameter("socks_c", k.get("socks", k.get("shirt", Color.BLUE)))
	mat.set_shader_parameter("band_c", k.get("band", k.get("trim", Color.WHITE)))
	mat.set_shader_parameter("boots_c", k.get("boots", Color(0.06, 0.06, 0.07)))
	mat.set_shader_parameter("num_c", k.get("num", k.get("trim", Color.WHITE)))
	mat.set_shader_parameter("num_o", k.get("num_o", k.get("shirt", Color.BLUE).darkened(0.35)))
	mat.set_shader_parameter("crest_a", k.get("crest_a", k.get("trim", Color.WHITE)))
	mat.set_shader_parameter("crest_b", k.get("crest_b", k.get("shirt", Color.BLUE)))
	mat.set_shader_parameter("gloves_c", k.get("gloves", Color(0.93, 0.95, 0.9)))
	var gk: bool = k.get("keeper", false)
	mat.set_shader_parameter("keeper", 1.0 if gk else 0.0)
	mat.set_shader_parameter("long_sleeves", 1.0 if k.get("long_sleeves", gk) else 0.0)

func set_look(l: Dictionary) -> void:
	mat.set_shader_parameter("skin_c", SKINS[clampi(int(l.get("skin", 1)), 0, SKINS.size() - 1)])
	mat.set_shader_parameter("hair_c", HAIR_COLORS[clampi(int(l.get("hair_color", 0)), 0, HAIR_COLORS.size() - 1)])
	mat.set_shader_parameter("beard", float(l.get("beard", 0.0)))
	mat.set_shader_parameter("hairline", HAIRLINES[hair_style])
	var h := float(l.get("height", 1.0))
	scale = Vector3(h, h, h)
	# Vücut yapısı: -1 ince … +1 iri (omuz/göğüs genişliği, kol ve uyluk kalınlığı)
	var bd := clampf(float(l.get("build", 0.0)), -1.0, 1.0)
	var sb := 1.0 + 0.06 * bd
	var tb := 1.0 + (0.05 if bd > 0.0 else 0.04) * bd
	skel.set_bone_pose_scale(B_SPINE, Vector3(sb, 1.0, 1.0 + 0.04 * bd))
	skel.set_bone_pose_scale(B_NECK, Vector3(1.0 / sb, 1.0, 1.0 / (1.0 + 0.04 * bd)))
	for T in [B_THIGH_L, B_THIGH_R]:
		skel.set_bone_pose_scale(T, Vector3(tb, 1.0, tb))
		skel.set_bone_pose_scale(T + 1, Vector3(1.0 / tb, 1.0, 1.0 / tb))

func set_number(n: int) -> void:
	mat.set_shader_parameter("number", n)

var wet_amount := 0.0
func set_wet(w: float) -> void:
	wet_amount = w
	mat.set_shader_parameter("wet", w)

func set_glow(g: float) -> void:
	mat.set_shader_parameter("glow", g)

static func get_shader() -> Shader:
	if _shader == null:
		_shader = load("res://shaders/player.gdshader")
	return _shader

static func global_rest(i: int) -> Vector3:
	var p := Vector3.ZERO
	var b := i
	while b >= 0:
		p += BONE_OFS[b]
		b = BONE_PARENT[b]
	return p

static func get_skin() -> Skin:
	if _skin == null:
		_skin = Skin.new()
		for i in B_COUNT:
			_skin.add_bind(i, Transform3D(Basis(), -global_rest(i)))
	return _skin

# ------------------------------------------------------------------ ağ üretimi
static func get_mesh(style: int, lod: int) -> ArrayMesh:
	var key := "%d_%d" % [style, lod]
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_vc = 0
	var hi := lod == 0
	_build_body(st, 20 if hi else 12, 12 if hi else 8, 18 if hi else 12)
	_build_hair(st, style, 18 if hi else 12)
	st.generate_normals()
	var m := st.commit()
	_meshes[key] = m
	return m

static func _vert(st: SurfaceTool, p: Vector3, region: int, uv: Vector2, b0: int, b1: int, w1: float) -> void:
	st.set_color(Color(float(region) / 16.0, 0.0, 0.0))
	st.set_uv(uv)
	st.set_bones(PackedInt32Array([b0, b1, 0, 0]))
	st.set_weights(PackedFloat32Array([1.0 - w1, w1, 0.0, 0.0]))
	st.add_vertex(p)
	_vc += 1

static func _tri(st: SurfaceTool, a: int, b: int, c: int, flip: bool) -> void:
	st.add_index(a)
	if flip:
		st.add_index(c)
		st.add_index(b)
	else:
		st.add_index(b)
		st.add_index(c)

static func _rp(a: float, b: float, th: float, n: float) -> Vector2:
	var c := cos(th)
	var s := sin(th)
	var e := 2.0 / n
	return Vector2(a * signf(c) * pow(absf(c), e), b * signf(s) * pow(absf(s), e))

## rings: [merkez, a, b, bölge, kemik0, kemik1, ağırlık1, v]. axis 0: halkalar XZ düzleminde (dik uzuv),
## axis 1: XY düzleminde (ileri uzanan krampon). Sarım yönü parametrelemeden gelir (Godot: dıştan saat yönü),
## böylece düz halka basamakları (yaka, etek) da doğru yüze bakar.
static func _loft(st: SurfaceTool, rings: Array, segs: int, n: float, axis: int, cap0: bool, cap1: bool) -> void:
	var start := _vc
	var row := segs + 1
	var c0: Vector3 = rings[0][0]
	var c1: Vector3 = rings[rings.size() - 1][0]
	var desc := (c1.y < c0.y) if axis == 0 else (c1.z < c0.z)
	var flip := (axis == 1) != desc
	for R in rings:
		var c: Vector3 = R[0]
		for j in row:
			var th := TAU * float(j) / float(segs)
			var q := _rp(R[1], R[2], th, n)
			var p := c + (Vector3(q.x, 0.0, q.y) if axis == 0 else Vector3(q.x, q.y, 0.0))
			_vert(st, p, R[3], Vector2(float(j) / float(segs), R[7]), R[4], R[5], R[6])
	for ri in rings.size() - 1:
		for j in segs:
			var i0 := start + ri * row + j
			_tri(st, i0, i0 + 1, i0 + row, flip)
			_tri(st, i0 + 1, i0 + row + 1, i0 + row, flip)
	for k in 2:
		if (k == 0 and not cap0) or (k == 1 and not cap1):
			continue
		var ri := 0 if k == 0 else rings.size() - 1
		var R: Array = rings[ri]
		var nb: Array = rings[1] if k == 0 else rings[rings.size() - 2]
		var c: Vector3 = R[0]
		var tip: Vector3 = c + (c - (nb[0] as Vector3)).normalized() * minf(R[1], R[2]) * 0.35
		var ci := _vc
		_vert(st, tip, R[3], Vector2(0.5, R[7]), R[4], R[5], R[6])
		for j in segs:
			var a := start + ri * row + j
			if k == 0:
				_tri(st, ci, a + 1, a, flip)
			else:
				_tri(st, ci, a, a + 1, flip)

static func _ellipsoid(st: SurfaceTool, c: Vector3, rad: Vector3, segs: int, region: int, bone: int, uv: Vector2) -> void:
	var rings := []
	var nr := 5
	for i in nr + 1:
		var f := -1.0 + 2.0 * float(i) / float(nr)
		var k := sqrt(maxf(0.0, 1.0 - f * f))
		rings.append([c + Vector3(0, rad.y * f * 0.96, 0), maxf(rad.x * k, 0.0015), maxf(rad.z * k, 0.0015), region, bone, bone, 0.0, uv.y])
	_loft(st, rings, segs, 2.0, 0, true, true)

static func _torso_w(y: float) -> Array:
	if y < 0.95:
		return [B_HIPS, B_HIPS, 0.0]
	if y < 1.08:
		return [B_HIPS, B_SPINE, (y - 0.95) / 0.13]
	if y < 1.2:
		return [B_SPINE, B_SPINE, 0.0]
	if y < 1.32:
		return [B_SPINE, B_CHEST, (y - 1.2) / 0.12]
	if y < 1.53:
		return [B_CHEST, B_CHEST, 0.0]
	return [B_CHEST, B_NECK, 0.4]

static func _build_body(st: SurfaceTool, segs_t: int, segs_l: int, segs_h: int) -> void:
	# --- Gövde + şort üstü + yaka
	var prof := [
		[0.835, 0.132, 0.092, -0.004, R_SHORTS],
		[0.88, 0.164, 0.11, -0.008, R_SHORTS],
		[0.93, 0.176, 0.117, -0.01, R_SHORTS],
		[0.985, 0.166, 0.111, -0.008, R_SHORTS],
		[1.005, 0.163, 0.109, -0.008, R_SHORTS],
		[1.005, 0.171, 0.117, -0.006, R_SHIRT],
		[1.025, 0.171, 0.117, -0.006, R_SHIRT],
		[1.09, 0.156, 0.11, 0.0, R_SHIRT],
		[1.18, 0.163, 0.116, 0.006, R_SHIRT],
		[1.27, 0.184, 0.13, 0.016, R_SHIRT],
		[1.35, 0.198, 0.134, 0.014, R_SHIRT],
		[1.42, 0.198, 0.124, 0.006, R_SHIRT],
		[1.447, 0.198, 0.114, 0.0, R_SHIRT],
		[1.472, 0.178, 0.1, -0.004, R_SHIRT],
		[1.503, 0.13, 0.082, -0.006, R_SHIRT],
		[1.518, 0.072, 0.066, 0.0, R_TRIM],
		[1.545, 0.063, 0.059, 0.004, R_TRIM],
	]
	var rings := []
	for p in prof:
		var w := _torso_w(p[0])
		rings.append([Vector3(0, p[0], p[3]), p[1], p[2], p[4], w[0], w[1], w[2], (float(p[0]) - 1.005) / 0.54])
	_loft(st, rings, segs_t, 2.6, 0, true, false)
	# --- Boyun
	var neck := [
		[1.46, 0.06, 0.062, 0.0, B_CHEST, B_NECK, 0.3],
		[1.505, 0.07, 0.068, 0.0, B_CHEST, B_NECK, 0.5],
		[1.535, 0.061, 0.06, 0.004, B_NECK, B_NECK, 0.0],
		[1.575, 0.054, 0.055, 0.008, B_NECK, B_HEAD, 0.3],
		[1.62, 0.05, 0.05, 0.012, B_NECK, B_HEAD, 0.8],
	]
	rings = []
	for p in neck:
		rings.append([Vector3(0, p[0], p[3]), p[1], p[2], R_SKIN, p[4], p[5], p[6], 0.0])
	_loft(st, rings, segs_l, 2.0, 0, false, false)
	# --- Kafa
	var head := [
		[1.578, 0.03, 0.026, 0.058], [1.592, 0.05, 0.046, 0.05], [1.615, 0.066, 0.068, 0.034], [1.645, 0.076, 0.086, 0.02],
		[1.68, 0.082, 0.098, 0.012], [1.715, 0.086, 0.103, 0.006], [1.75, 0.087, 0.104, 0.0], [1.785, 0.081, 0.097, -0.004],
		[1.81, 0.066, 0.08, -0.008], [1.828, 0.04, 0.05, -0.01], [1.836, 0.012, 0.016, -0.01],
	]
	rings = []
	for p in head:
		rings.append([Vector3(0, p[0], p[3]), p[1], p[2], R_FACE, B_HEAD, B_HEAD, 0.0, (float(p[0]) - 1.575) / 0.262])
	_loft(st, rings, segs_h, 2.2, 0, true, true)
	# Burun ve kulaklar (yüz bölgesi; UV yüz özelliklerinin dışında)
	_ellipsoid(st, Vector3(0, 1.684, 0.106), Vector3(0.012, 0.022, 0.016), 8, R_SKIN, B_HEAD, Vector2(0.25, 0.42))
	for sd: float in [-1.0, 1.0]:
		_ellipsoid(st, Vector3(sd * 0.086, 1.695, 0.0), Vector3(0.011, 0.026, 0.018), 8, R_SKIN, B_HEAD, Vector2(0.0, 0.46))
	# --- Kollar ve eller
	for sd: float in [1.0, -1.0]:
		var ua := B_UARM_L if sd > 0 else B_UARM_R
		var fa := ua + 1
		var hd := ua + 2
		var x0 := 0.212 * sd
		var arm := [
			[1.5, 0.024, 0.026, R_SLEEVE, B_CHEST, ua, 0.35, -0.01],
			[1.488, 0.044, 0.046, R_SLEEVE, B_CHEST, ua, 0.5, -0.006],
			[1.458, 0.056, 0.056, R_SLEEVE, B_CHEST, ua, 0.8, 0.0],
			[1.4, 0.064, 0.063, R_SLEEVE, ua, ua, 0.0, 0.004],
			[1.335, 0.063, 0.062, R_SLEEVE, ua, ua, 0.0, 0.004],
			[1.312, 0.064, 0.063, R_TRIM, ua, ua, 0.0, 0.004],
			[1.29, 0.064, 0.063, R_TRIM, ua, ua, 0.0, 0.004],
			[1.29, 0.055, 0.057, R_ARMS, ua, ua, 0.0, 0.003],
			[1.23, 0.054, 0.056, R_ARMS, ua, ua, 0.0, 0.002],
			[1.19, 0.045, 0.047, R_ARMS, ua, fa, 0.3, 0.002],
			[1.16, 0.042, 0.044, R_ARMS, ua, fa, 0.7, 0.002],
			[1.12, 0.05, 0.051, R_ARMS, fa, fa, 0.0, 0.002],
			[1.04, 0.043, 0.044, R_ARMS, fa, fa, 0.0, 0.002],
			[0.95, 0.029, 0.026, R_ARMS, fa, fa, 0.0, 0.002],
			[0.92, 0.028, 0.024, R_ARMS, fa, hd, 0.5, 0.002],
		]
		rings = []
		for p in arm:
			rings.append([Vector3(x0 + sd * float(p[7]), p[0], -0.01), p[1], p[2], p[3], p[4], p[5], p[6], 0.0])
		_loft(st, rings, segs_l, 2.0, 0, true, true)
		var hand := [[0.93, 0.022, 0.03], [0.885, 0.021, 0.042], [0.835, 0.019, 0.043], [0.785, 0.017, 0.037], [0.757, 0.013, 0.022]]
		rings = []
		for p in hand:
			rings.append([Vector3(x0 - sd * 0.004, p[0], -0.006), p[1], p[2], R_HANDS, hd, hd, 0.0, 0.0])
		_loft(st, rings, maxi(segs_l - 2, 6), 2.0, 0, false, true)
		# Başparmak (avucun önünde) ve parmak boğumu çıkıntısı
		_ellipsoid(st, Vector3(x0 - sd * 0.01, 0.872, 0.034), Vector3(0.011, 0.03, 0.012), 6, R_HANDS, hd, Vector2(0.0, 0.0))
		_ellipsoid(st, Vector3(x0 + sd * 0.004, 0.842, -0.004), Vector3(0.016, 0.014, 0.038), 6, R_HANDS, hd, Vector2(0.0, 0.0))
	# --- Bacaklar
	for sd: float in [1.0, -1.0]:
		var th := B_THIGH_L if sd > 0 else B_THIGH_R
		var sh := th + 1
		var ft := th + 2
		var leg := [
			[0.985, 0.088, 0.092, 0.0, R_SHORTS, B_HIPS, th, 0.4],
			[0.9, 0.096, 0.1, 0.0, R_SHORTS, th, th, 0.0],
			[0.8, 0.1, 0.104, 0.0, R_SHORTS, th, th, 0.0],
			[0.745, 0.101, 0.105, 0.0, R_SHORTS, th, th, 0.0],
			[0.73, 0.1, 0.104, 0.0, R_SHORTS, th, th, 0.0],
			[0.73, 0.079, 0.082, 0.0, R_SKIN, th, th, 0.0],
			[0.66, 0.075, 0.08, 0.004, R_SKIN, th, th, 0.0],
			[0.58, 0.064, 0.068, 0.004, R_SKIN, th, th, 0.0],
			[0.52, 0.05, 0.054, 0.004, R_SKIN, th, sh, 0.2],
			[0.48, 0.048, 0.052, 0.006, R_SKIN, th, sh, 0.5],
			[0.455, 0.049, 0.052, 0.004, R_BAND, th, sh, 0.8],
			[0.43, 0.051, 0.054, 0.002, R_BAND, sh, sh, 0.0],
			[0.41, 0.051, 0.055, 0.0, R_SOCKS, sh, sh, 0.0],
			[0.35, 0.056, 0.066, -0.01, R_SOCKS, sh, sh, 0.0],
			[0.27, 0.046, 0.052, -0.005, R_SOCKS, sh, sh, 0.0],
			[0.18, 0.036, 0.038, 0.0, R_SOCKS, sh, sh, 0.0],
			[0.11, 0.032, 0.034, 0.0, R_SOCKS, sh, ft, 0.3],
			[0.07, 0.034, 0.04, 0.0, R_SOCKS, sh, ft, 0.7],
		]
		rings = []
		for p in leg:
			var x := 0.095 * sd - sd * 0.006 * clampf((0.73 - float(p[0])) / 0.3, 0.0, 1.0)
			rings.append([Vector3(x, p[0], p[3]), p[1], p[2], p[4], p[5], p[6], p[7], 0.0])
		_loft(st, rings, segs_l + 2, 2.0, 0, true, false)
		# Krampon (ileri eksenli)
		var boot := [[-0.075, 0.022, 0.028, 0.045], [-0.06, 0.036, 0.042, 0.05], [-0.02, 0.043, 0.048, 0.055], [0.04, 0.046, 0.042, 0.048],
			[0.1, 0.048, 0.032, 0.038], [0.16, 0.044, 0.024, 0.03], [0.2, 0.032, 0.018, 0.024], [0.222, 0.012, 0.01, 0.02]]
		rings = []
		for p in boot:
			rings.append([Vector3(0.089 * sd, p[3], p[0]), p[1], p[2], R_BOOTS, ft, ft, 0.0, 0.0])
		_loft(st, rings, segs_l, 2.3, 1, true, true)

static func _build_hair(st: SurfaceTool, style: int, segs: int) -> void:
	if style == 5:
		return
	var k: float = [1.045, 1.018, 1.06, 1.2, 1.06][style]
	var top_add: float = [0.012, 0.002, 0.045, 0.05, 0.016][style]
	var head := [
		[1.615, 0.066, 0.068, 0.034], [1.645, 0.076, 0.086, 0.02], [1.68, 0.082, 0.098, 0.012], [1.715, 0.086, 0.103, 0.006],
		[1.75, 0.087, 0.104, 0.0], [1.785, 0.081, 0.097, -0.004], [1.81, 0.066, 0.08, -0.008], [1.828, 0.04, 0.05, -0.01], [1.838, 0.012, 0.016, -0.01],
	]
	var rings := []
	if style == 4:
		rings.append([Vector3(0, 1.53, -0.03), 0.07, 0.075, R_HAIR, B_HEAD, B_HEAD, 0.0, -0.17])
		rings.append([Vector3(0, 1.575, -0.02), 0.088, 0.096, R_HAIR, B_HEAD, B_HEAD, 0.0, 0.0])
	for p in head:
		var y: float = p[0]
		var f := clampf((y - 1.615) / 0.223, 0.0, 1.0)
		var kk: float = k * (1.0 + (0.06 if style == 3 else 0.0) * sin(f * PI))
		var zo: float = float(p[3]) - 0.005 + (0.012 * f if style == 2 else 0.0)
		rings.append([Vector3(0, y + top_add * f * f, zo), float(p[1]) * kk + 0.002, float(p[2]) * kk + 0.003, R_HAIR, B_HEAD, B_HEAD, 0.0, (y - 1.575) / 0.262])
	_loft(st, rings, segs, 2.2, 0, false, true)

# ------------------------------------------------------------------ poz
static func _env(k: float, fin: float, fout: float) -> float:
	return smoothstep(0.0, fin, k) * (1.0 - smoothstep(1.0 - fout, 1.0, k))

static func anim_length(a: String) -> float:
	match a:
		"pass": return 0.34
		"shot": return 0.46
		"lob": return 0.48
		"chip": return 0.42
		"volley": return 0.46
		"header": return 0.5
		"slide": return 0.95
		"tackle": return 0.42
		"dive_low", "dive", "dive_high": return 1.1
		"catch": return 0.5
		"gk_throw": return 0.7
		"gk_roll": return 0.7
		"gk_kick": return 0.55
		"throw": return 0.75
		"trap": return 0.26
		"skill": return 0.5
		"drag": return 0.42
		"fall": return 1.6
		"dejected": return 2.6
		"card": return 1.8
		"celebrate", "cel_run", "cel_slide", "cel_jump", "cel_point", "cel_join", "clap": return 99.0
	return 0.0

## Saf poz. a: eylem, t: eylem süresi, ph: adım evresi, spd: hız, side: eylem tarafı (+1 sağ ayak / sola uçuş),
## ln: eğilme (x dönüş, y ivme), lv: yerel hız (x sola, y ileri), look: baş (x sapma, y eğim), stance: duruş.
func pose(a: String, t: float, ph: float, spd: float, side: float, ln: Vector2, lv: Vector2, look: Vector2, stance: int) -> void:
	var r := _r
	r.fill(Vector3.ZERO)
	var run := clampf(spd / 7.0, 0.0, 1.35)
	var rk := clampf(run / 1.3, 0.0, 1.0)
	var mov := clampf(spd / 1.4, 0.0, 1.0)
	var fw := 1.0
	var lat := 0.0
	if spd > 0.25:
		fw = clampf(lv.y / spd, -1.0, 1.0)
		lat = clampf(lv.x / spd, -1.0, 1.0)
	var s := sin(ph)
	var dirf := 1.0 if fw >= -0.25 else -1.0
	var fwd_amt := clampf(absf(fw) * 1.3, 0.0, 1.0)
	var lat_amt := clampf(absf(lat) * 1.3, 0.0, 1.0) * (1.0 - fwd_amt * 0.6)
	# --- Bacaklar: koşu döngüsü (sol uyluk ph=π/2'de önde)
	var amp := lerpf(0.36, 1.0, rk) * mov
	var sw := amp * fwd_amt * dirf
	var kf := lerpf(0.45, 1.85, rk) * mov * fwd_amt
	var cph := cos(ph + 0.4) * dirf
	var kl := 0.08 + 0.12 * mov + kf * pow(maxf(0.0, cph), 1.5)
	var kr := 0.08 + 0.12 * mov + kf * pow(maxf(0.0, -cph), 1.5)
	var zl := 0.0
	var zr := 0.0
	if lat_amt > 0.01:
		var asd := amp * 0.55 * lat_amt + 0.12 * lat_amt
		if lat > 0.0:
			zl = asd * maxf(0.0, s)
			zr = asd * 0.55 * maxf(0.0, -s)
		else:
			zr = -asd * maxf(0.0, s)
			zl = -asd * 0.55 * maxf(0.0, -s)
		kl += 0.3 * lat_amt * maxf(0.0, s)
		kr += 0.3 * lat_amt * maxf(0.0, -s)
	r[B_THIGH_L] = Vector3(-sw * s, 0.0, zl + 0.02)
	r[B_THIGH_R] = Vector3(sw * s, 0.0, zr - 0.02)
	r[B_SHIN_L] = Vector3(kl, 0.0, 0.0)
	r[B_SHIN_R] = Vector3(kr, 0.0, 0.0)
	# --- Kollar
	var aamp := lerpf(0.28, 0.95, rk) * mov * (0.3 + 0.7 * fwd_amt)
	var abd := 0.1 + 0.08 * run
	r[B_UARM_L] = Vector3(aamp * s * dirf, 0.0, abd)
	r[B_UARM_R] = Vector3(-aamp * s * dirf, 0.0, -abd)
	var el := 0.25 + 1.05 * clampf(run, 0.0, 1.2) * mov
	r[B_FARM_L] = Vector3(-(el + 0.3 * mov * maxf(0.0, -s * dirf)), 0.0, 0.0)
	r[B_FARM_R] = Vector3(-(el + 0.3 * mov * maxf(0.0, s * dirf)), 0.0, 0.0)
	# --- Gövde ve baş
	var lean_f := 0.03 + 0.14 * run * fwd_amt + ln.y * 0.5 - 0.08 * maxf(0.0, -fw) * mov
	var idle := 1.0 - mov
	r[B_ROOT] = Vector3(ln.y * 0.22, 0.0, ln.x * 0.9)
	r[B_HIPS] = Vector3(0.0, -0.14 * sw * s, -0.035 * sin(ph * 0.5) * idle)
	r[B_SPINE] = Vector3(lean_f * 0.6, look.x * 0.12, 0.035 * sin(ph * 0.5) * idle)
	r[B_CHEST] = Vector3(lean_f * 0.4 + 0.022 * sin(ph * 0.9) * idle, 0.22 * sw * s + look.x * 0.15, 0.0)
	r[B_NECK] = Vector3(-lean_f * 0.35, look.x * 0.25, 0.0)
	r[B_HEAD] = Vector3(-lean_f * 0.4 + look.y, look.x * 0.5, 0.0)
	# --- Duruşlar
	if stance == ST_JOCKEY:
		r[B_THIGH_L] += Vector3(-0.38, 0, 0.06)
		r[B_THIGH_R] += Vector3(-0.38, 0, -0.06)
		r[B_SHIN_L] += Vector3(0.72, 0, 0)
		r[B_SHIN_R] += Vector3(0.72, 0, 0)
		r[B_SPINE].x += 0.26
		r[B_HEAD].x -= 0.22
		r[B_UARM_L] = Vector3(r[B_UARM_L].x * 0.4 - 0.15, 0.0, 0.45)
		r[B_UARM_R] = Vector3(r[B_UARM_R].x * 0.4 - 0.15, 0.0, -0.45)
		r[B_FARM_L] = Vector3(-0.85, 0, 0)
		r[B_FARM_R] = Vector3(-0.85, 0, 0)
	elif stance == ST_GK:
		r[B_THIGH_L] += Vector3(-0.5, 0, 0.1)
		r[B_THIGH_R] += Vector3(-0.5, 0, -0.1)
		r[B_SHIN_L] += Vector3(0.95, 0, 0)
		r[B_SHIN_R] += Vector3(0.95, 0, 0)
		r[B_SPINE].x += 0.32
		r[B_CHEST].x += 0.08
		r[B_HEAD].x -= 0.3
		r[B_UARM_L] = Vector3(-0.6, 0.0, 0.55)
		r[B_UARM_R] = Vector3(-0.6, 0.0, -0.55)
		r[B_FARM_L] = Vector3(-0.7, 0, 0)
		r[B_FARM_R] = Vector3(-0.7, 0, 0)
	elif stance == ST_HOLD:
		r[B_UARM_L] = Vector3(-0.85, 0.0, 0.22)
		r[B_UARM_R] = Vector3(-0.85, 0.0, -0.22)
		r[B_FARM_L] = Vector3(-1.25, -0.4, 0)
		r[B_FARM_R] = Vector3(-1.25, 0.4, 0)
	# --- Eylemler
	var ground := true
	var jump := 0.0
	var L := anim_length(a)
	var k := clampf(t / L, 0.0, 1.0) if L > 0.0 else 0.0
	match a:
		"pass":
			_kick(r, k, side > 0.0, 0.35, 0.0, 0.0)
		"shot":
			_kick(r, k, side > 0.0, 1.0, 0.05, 0.45)
		"lob":
			_kick(r, k, side > 0.0, 0.75, 1.0, 0.0)
		"chip":
			_kick(r, k, side > 0.0, 0.45, 0.8, 0.0)
		"volley":
			_kick(r, k, side > 0.0, 1.0, 0.35, 0.0)
			var sd := -1.0 if side > 0.0 else 1.0
			var w := _env(k, 0.12, 0.3)
			r[B_ROOT].z += -sd * 0.35 * w
			r[B_THIGH_R if side > 0.0 else B_THIGH_L].z += sd * 0.55 * w
		"header":
			var w := _env(k, 0.08, 0.22)
			jump = sin(clampf(k / 0.85, 0.0, 1.0) * PI) * 0.45 * w
			var snap := smoothstep(0.32, 0.55, k)
			r[B_THIGH_L] = r[B_THIGH_L].lerp(Vector3(-0.35, 0, 0.06), w)
			r[B_THIGH_R] = r[B_THIGH_R].lerp(Vector3(-0.1, 0, -0.06), w)
			r[B_SHIN_L] = r[B_SHIN_L].lerp(Vector3(0.95, 0, 0), w)
			r[B_SHIN_R] = r[B_SHIN_R].lerp(Vector3(0.55, 0, 0), w)
			r[B_SPINE] = r[B_SPINE].lerp(Vector3(lerpf(-0.4, 0.45, snap), 0, 0), w)
			r[B_CHEST] = r[B_CHEST].lerp(Vector3(lerpf(-0.2, 0.3, snap), 0, 0), w)
			r[B_HEAD] = r[B_HEAD].lerp(Vector3(lerpf(-0.35, 0.45, snap), 0, 0), w)
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(-0.9, 0, 0.75), w)
			r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(-0.9, 0, -0.75), w)
			r[B_FARM_L] = r[B_FARM_L].lerp(Vector3(-0.9, 0, 0), w)
			r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-0.9, 0, 0), w)
		"slide":
			ground = false
			var down := smoothstep(0.0, 0.16, k) * (1.0 - smoothstep(0.74, 1.0, k))
			var lead_r := side > 0.0
			var LT := B_THIGH_R if lead_r else B_THIGH_L
			var TT := B_THIGH_L if lead_r else B_THIGH_R
			var sd := -1.0 if lead_r else 1.0
			hip_off = Vector3(0, -0.76 * down, 0)
			r[B_HIPS] = r[B_HIPS].lerp(Vector3(-1.05, 0, sd * 0.12), down)
			r[LT] = r[LT].lerp(Vector3(-0.48, 0, sd * 0.05), down)
			r[LT + 1] = r[LT + 1].lerp(Vector3(0.05, 0, 0), down)
			r[LT + 2] = r[LT + 2].lerp(Vector3(0.3, 0, 0), down)
			r[TT] = r[TT].lerp(Vector3(-0.05, 0, -sd * 0.38), down)
			r[TT + 1] = r[TT + 1].lerp(Vector3(2.45, 0, 0), down)
			r[B_SPINE] = r[B_SPINE].lerp(Vector3(0.42, 0, 0), down)
			r[B_HEAD] = r[B_HEAD].lerp(Vector3(0.35, 0, 0), down)
			var arm_b := B_UARM_L if lead_r else B_UARM_R
			var arm_f := B_UARM_R if lead_r else B_UARM_L
			r[arm_b] = r[arm_b].lerp(Vector3(0.7, 0, -sd * 0.5), down)
			r[arm_b + 1] = r[arm_b + 1].lerp(Vector3(-0.1, 0, 0), down)
			r[arm_f] = r[arm_f].lerp(Vector3(-1.0, 0, sd * 0.6), down)
		"tackle":
			var w := _env(k, 0.15, 0.35)
			var rr := side > 0.0
			var T := B_THIGH_R if rr else B_THIGH_L
			var P := B_THIGH_L if rr else B_THIGH_R
			var sd := -1.0 if rr else 1.0
			var reach := sin(clampf(k / 0.6, 0.0, 1.0) * PI * 0.5)
			r[T] = r[T].lerp(Vector3(-0.95 * reach, 0, sd * 0.28), w)
			r[T + 1] = r[T + 1].lerp(Vector3(0.15, 0, 0), w)
			r[T + 2] = r[T + 2].lerp(Vector3(-0.3, 0, 0), w)
			r[P] = r[P].lerp(Vector3(0.1, 0, 0), w)
			r[P + 1] = r[P + 1].lerp(Vector3(0.75, 0, 0), w)
			r[B_SPINE] = r[B_SPINE].lerp(Vector3(0.35, 0, -sd * 0.12), w)
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(-0.3, 0, 0.55), w)
			r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(-0.3, 0, -0.55), w)
		"dive_low", "dive", "dive_high":
			ground = false
			var h := 0.0 if a == "dive_low" else (0.55 if a == "dive" else 1.0)
			var sd := signf(side) if side != 0.0 else 1.0
			var up := smoothstep(0.0, 0.2, k)
			var air := sin(clampf(k / 0.62, 0.0, 1.0) * PI)
			var land := smoothstep(0.55, 0.78, k)
			var rise := smoothstep(0.86, 1.0, k)
			var roll := -sd * (1.25 + 0.2 * h) * up * (1.0 - rise)
			var center := lerpf(0.4, 1.25, h) * air + lerpf(0.98, 0.2, maxf(up * 0.5, land)) * (1.0 - air)
			hip_off = Vector3(0, lerpf(center - 0.98, 0.0, rise), 0)
			r[B_HIPS] = Vector3(0.1 * up, 0.0, roll)
			r[B_SPINE] = Vector3(0.05, 0.0, roll * 0.12)
			var reach_a := -2.85 * up * (1.0 - rise)
			r[B_UARM_L] = Vector3(reach_a, 0.0, 0.18 + sd * 0.1)
			r[B_UARM_R] = Vector3(reach_a, 0.0, -0.18 + sd * 0.1)
			r[B_FARM_L] = Vector3(-0.15, 0, 0)
			r[B_FARM_R] = Vector3(-0.15, 0, 0)
			r[B_THIGH_L] = Vector3(-0.25 * up, 0, 0.2 * up * sd)
			r[B_THIGH_R] = Vector3(0.2 * up, 0, 0.12 * up * sd)
			r[B_SHIN_L] = Vector3(0.35 * up, 0, 0)
			r[B_SHIN_R] = Vector3(0.75 * up, 0, 0)
			r[B_HEAD] = Vector3(0.0, sd * 0.3 * up, -roll * 0.25)
		"catch":
			var w := _env(k, 0.12, 0.3)
			var hgt := clampf(side, 0.0, 1.0)
			var ax := -(0.9 + 1.5 * hgt)
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(ax, 0, 0.18), w)
			r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(ax, 0, -0.18), w)
			r[B_FARM_L] = r[B_FARM_L].lerp(Vector3(-0.35, -0.3, 0), w)
			r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-0.35, 0.3, 0), w)
			var crouch := (1.0 - hgt) * 0.9
			r[B_THIGH_L] = r[B_THIGH_L].lerp(Vector3(-0.45 * crouch, 0, 0.08), w)
			r[B_THIGH_R] = r[B_THIGH_R].lerp(Vector3(-0.45 * crouch, 0, -0.08), w)
			r[B_SHIN_L] = r[B_SHIN_L].lerp(Vector3(0.95 * crouch, 0, 0), w)
			r[B_SHIN_R] = r[B_SHIN_R].lerp(Vector3(0.95 * crouch, 0, 0), w)
			r[B_SPINE] = r[B_SPINE].lerp(Vector3(0.3 * crouch, 0, 0), w)
			jump = 0.25 * hgt * sin(k * PI)
		"gk_throw", "gk_roll":
			var w := _env(k, 0.1, 0.25)
			var under := a == "gk_roll"
			var q := smoothstep(0.0, 0.5, k)
			var rel := smoothstep(0.45, 0.65, k)
			if under:
				r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(lerpf(0.0, 0.9, q) - 1.6 * rel, 0, -0.1), w)
				r[B_THIGH_L] = r[B_THIGH_L].lerp(Vector3(-0.7, 0, 0.05), w)
				r[B_SHIN_L] = r[B_SHIN_L].lerp(Vector3(1.0, 0, 0), w)
				r[B_THIGH_R] = r[B_THIGH_R].lerp(Vector3(0.35, 0, 0), w)
				r[B_SHIN_R] = r[B_SHIN_R].lerp(Vector3(1.2, 0, 0), w)
				r[B_SPINE] = r[B_SPINE].lerp(Vector3(0.55, 0, 0), w)
			else:
				r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(lerpf(-1.2, -2.9, q) + 2.2 * rel, 0, -0.25), w)
				r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-1.2 * (1.0 - rel), 0, 0), w)
				r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(-1.2, 0, 0.3), w)
				r[B_SPINE] = r[B_SPINE].lerp(Vector3(lerpf(-0.25, 0.35, rel), 0.4 * (1.0 - rel), 0), w)
		"gk_kick":
			_kick(r, k, true, 0.9, 0.9, 0.0)
			var w := _env(k, 0.1, 0.3)
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(-0.8, 0, 0.4), w)
		"throw":
			var w := _env(k, 0.1, 0.22)
			var q := smoothstep(0.0, 0.5, k)
			var rel := smoothstep(0.5, 0.68, k)
			var ax := lerpf(-1.0, -3.35, q) + 2.4 * rel
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(ax, 0, 0.22), w)
			r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(ax, 0, -0.22), w)
			r[B_FARM_L] = r[B_FARM_L].lerp(Vector3(-1.1 * (1.0 - rel) * q, 0, 0), w)
			r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-1.1 * (1.0 - rel) * q, 0, 0), w)
			r[B_SPINE] = r[B_SPINE].lerp(Vector3(lerpf(-0.32, 0.3, rel), 0, 0), w)
			r[B_THIGH_L] = r[B_THIGH_L].lerp(Vector3(-0.3, 0, 0.04), w)
			r[B_SHIN_L] = r[B_SHIN_L].lerp(Vector3(0.35, 0, 0), w)
		"trap":
			var w := _env(k, 0.2, 0.4)
			var T := B_THIGH_R if side > 0.0 else B_THIGH_L
			r[T] = r[T].lerp(Vector3(-0.4, 0, 0), w)
			r[T + 1] = r[T + 1].lerp(Vector3(0.55, 0, 0), w)
			r[T + 2] = r[T + 2].lerp(Vector3(-0.35, 0, 0), w)
		"skill":
			var w := _env(k, 0.1, 0.25)
			var sd := -1.0 if side > 0.0 else 1.0
			var T := B_THIGH_R if side > 0.0 else B_THIGH_L
			var arc := sin(k * PI)
			r[T] = r[T].lerp(Vector3(-0.45 * arc, 0, -sd * 0.55 * sin(k * TAU)), w)
			r[T + 1] = r[T + 1].lerp(Vector3(0.9 * arc, 0, 0), w)
			r[B_ROOT].z += sd * 0.22 * arc * w
			r[B_SPINE] = r[B_SPINE].lerp(Vector3(0.2, 0, -sd * 0.15 * arc), w)
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(-0.2, 0, 0.6), w)
			r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(-0.2, 0, -0.6), w)
		"drag":
			var w := _env(k, 0.1, 0.3)
			var T := B_THIGH_R if side > 0.0 else B_THIGH_L
			var q := smoothstep(0.1, 0.7, k)
			r[T] = r[T].lerp(Vector3(lerpf(-0.55, 0.25, q), 0, 0), w)
			r[T + 1] = r[T + 1].lerp(Vector3(lerpf(0.25, 0.9, q), 0, 0), w)
			r[T + 2] = r[T + 2].lerp(Vector3(-0.4, 0, 0), w)
			r[B_SPINE] = r[B_SPINE].lerp(Vector3(-0.12, 0, 0), w)
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(-0.3, 0, 0.5), w)
			r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(-0.3, 0, -0.5), w)
		"fall":
			ground = false
			var down := smoothstep(0.0, 0.25, k) * (1.0 - smoothstep(0.72, 1.0, k))
			hip_off = Vector3(0, -0.8 * down, 0)
			r[B_HIPS] = r[B_HIPS].lerp(Vector3(1.42, 0, side * 0.2), down)
			r[B_SPINE] = r[B_SPINE].lerp(Vector3(-0.15, 0, 0), down)
			r[B_HEAD] = r[B_HEAD].lerp(Vector3(-0.55, 0.3, 0), down)
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(-1.45, 0, 0.35), down)
			r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(-1.2, 0, -0.45), down)
			r[B_FARM_L] = r[B_FARM_L].lerp(Vector3(-0.5, 0, 0), down)
			r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-0.7, 0, 0), down)
			r[B_THIGH_L] = r[B_THIGH_L].lerp(Vector3(0.05, 0, 0.08), down)
			r[B_THIGH_R] = r[B_THIGH_R].lerp(Vector3(-0.2, 0, -0.05), down)
			r[B_SHIN_L] = r[B_SHIN_L].lerp(Vector3(0.2, 0, 0), down)
			r[B_SHIN_R] = r[B_SHIN_R].lerp(Vector3(0.9, 0, 0), down)
		"dejected":
			var w := _env(k, 0.1, 0.2)
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(-2.35, 0.0, 0.95), w)
			r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(-2.35, 0.0, -0.95), w)
			r[B_FARM_L] = r[B_FARM_L].lerp(Vector3(-2.15, 0, 0), w)
			r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-2.15, 0, 0), w)
			r[B_HEAD] = r[B_HEAD].lerp(Vector3(0.35 + 0.1 * sin(t * 2.0), 0.2 * sin(t * 1.3), 0), w)
			r[B_SPINE] = r[B_SPINE].lerp(Vector3(0.12, 0, 0), w)
		"card":
			var w := _env(k, 0.12, 0.2)
			r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(-3.05, 0.0, -0.08), w)
			r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-0.05, 0, 0), w)
			r[B_HEAD] = r[B_HEAD].lerp(Vector3(-0.1, 0, 0), w)
		"celebrate", "cel_run":
			r[B_UARM_L] = Vector3(-0.15, 0.0, 1.45)
			r[B_UARM_R] = Vector3(-0.15, 0.0, -1.45)
			r[B_FARM_L] = Vector3(-0.1, 0, 0)
			r[B_FARM_R] = Vector3(-0.1, 0, 0)
			r[B_ROOT].z += 0.2 * sin(t * 2.2)
			r[B_HEAD].x -= 0.25
		"cel_slide":
			var q := smoothstep(0.0, 0.25, t)
			r[B_THIGH_L] = r[B_THIGH_L].lerp(Vector3(0.25, 0, 0.12), q)
			r[B_THIGH_R] = r[B_THIGH_R].lerp(Vector3(0.25, 0, -0.12), q)
			r[B_SHIN_L] = r[B_SHIN_L].lerp(Vector3(1.75, 0, 0), q)
			r[B_SHIN_R] = r[B_SHIN_R].lerp(Vector3(1.75, 0, 0), q)
			r[B_FOOT_L] = Vector3(0.6, 0, 0)
			r[B_FOOT_R] = Vector3(0.6, 0, 0)
			var pump := maxf(0.0, sin(t * 6.0)) * smoothstep(1.2, 1.5, t)
			r[B_SPINE] = r[B_SPINE].lerp(Vector3(-0.42 + 0.2 * pump, 0, 0), q)
			r[B_HEAD] = r[B_HEAD].lerp(Vector3(-0.5, 0, 0), q)
			r[B_UARM_L] = r[B_UARM_L].lerp(Vector3(-2.6 + pump * 0.6, 0, 0.55), q)
			r[B_UARM_R] = r[B_UARM_R].lerp(Vector3(-2.6 + pump * 0.6, 0, -0.55), q)
			r[B_FARM_L] = r[B_FARM_L].lerp(Vector3(-0.3 - pump, 0, 0), q)
			r[B_FARM_R] = r[B_FARM_R].lerp(Vector3(-0.3 - pump, 0, 0), q)
		"cel_jump":
			var hop := absf(sin(t * 4.2))
			jump = hop * 0.32
			r[B_UARM_R] = Vector3(-2.95 + 0.3 * hop, 0, -0.15)
			r[B_FARM_R] = Vector3(-0.2, 0, 0)
			r[B_UARM_L] = Vector3(-0.6, 0, 0.5)
			r[B_FARM_L] = Vector3(-1.6, 0, 0)
			r[B_THIGH_L].x -= 0.4 * hop
			r[B_SHIN_L].x += 0.9 * hop
			r[B_HEAD].x -= 0.3
		"cel_point":
			r[B_UARM_L] = Vector3(-2.95, 0, 0.18)
			r[B_UARM_R] = Vector3(-2.95, 0, -0.18)
			r[B_FARM_L] = Vector3(-0.08, 0, 0)
			r[B_FARM_R] = Vector3(-0.08, 0, 0)
			r[B_HEAD].x -= 0.55
			r[B_SPINE].x -= 0.12
		"cel_join":
			var hop := absf(sin(t * 3.6 + float(get_instance_id() % 7)))
			jump = hop * 0.18
			r[B_UARM_L] = Vector3(-2.3 + 0.4 * hop, 0, 0.65)
			r[B_UARM_R] = Vector3(-2.3 + 0.4 * hop, 0, -0.65)
			r[B_FARM_L] = Vector3(-0.4, 0, 0)
			r[B_FARM_R] = Vector3(-0.4, 0, 0)
		"arms_crossed":
			r[B_UARM_L] = Vector3(-0.55, 0.0, 0.42)
			r[B_UARM_R] = Vector3(-0.55, 0.0, -0.42)
			r[B_FARM_L] = Vector3(-1.5, -1.1, 0.0)
			r[B_FARM_R] = Vector3(-1.5, 1.1, 0.0)
			r[B_CHEST] = r[B_CHEST] + Vector3(-0.04 + 0.015 * sin(t * 1.6), 0, 0)
			r[B_HEAD] = Vector3(-0.06, look.x, 0.0)
		"clap":
			var cl := absf(sin(t * 9.0))
			r[B_UARM_L] = Vector3(-1.05, -0.2, 0.3 * cl + 0.05)
			r[B_UARM_R] = Vector3(-1.05, 0.2, -0.3 * cl - 0.05)
			r[B_FARM_L] = Vector3(-0.7, -0.5, 0)
			r[B_FARM_R] = Vector3(-0.7, 0.5, 0)
	# --- Ayak tabanı zemine paralel + kalça yüksekliği (yere basan bacak)
	var ab := r[B_ROOT].x + r[B_HIPS].x
	for leg in 2:
		var T := B_THIGH_L if leg == 0 else B_THIGH_R
		if r[T + 2] == Vector3.ZERO:
			var tot: float = ab + r[T].x + r[T + 1].x
			r[T + 2] = Vector3(-tot * 0.85 - 0.08 * mov * maxf(0.0, (cph if leg == 0 else -cph)), 0.0, 0.0)
	if ground:
		var reqs := [0.0, 0.0]
		for leg in 2:
			var T := B_THIGH_L if leg == 0 else B_THIGH_R
			var th: float = ab + r[T].x
			var cz := cos(r[T].z + r[B_HIPS].z + r[B_ROOT].z)
			reqs[leg] = (L_THIGH * cos(th) + L_SHIN * cos(th + r[T + 1].x)) * cz - LEG
		var base := maxf(reqs[0], reqs[1])
		var bob := run * fwd_amt * (0.05 * absf(s) - 0.02)
		hip_off = Vector3(0.0, maxf(base, base + bob) + jump, 0.0)
	for i in B_COUNT:
		skel.set_bone_pose_rotation(i, Quaternion.from_euler(r[i]))
	skel.set_bone_pose_position(B_HIPS, _rest_hips + hip_off)

## Vuruş: k 0..1, right: sağ ayak, power: güç, loft: havalı, low: yerden sert.
func _kick(r: PackedVector3Array, k: float, right: bool, power: float, loft: float, low: float) -> void:
	var T := B_THIGH_R if right else B_THIGH_L
	var P := B_THIGH_L if right else B_THIGH_R
	var arm_o := B_UARM_L if right else B_UARM_R
	var arm_s := B_UARM_R if right else B_UARM_L
	var sd := -1.0 if right else 1.0
	var w := _env(k, 0.1, 0.28)
	var back := 0.45 + 0.5 * power
	var thru := -(0.7 + 0.55 * power + 0.45 * loft)
	var th: float
	var kn: float
	if k < 0.38:
		var q := k / 0.38
		th = lerpf(-0.1, back, 1.0 - (1.0 - q) * (1.0 - q))
		kn = lerpf(0.3, 1.4 + 0.35 * power, q)
	elif k < 0.55:
		var q := (k - 0.38) / 0.17
		th = lerpf(back, thru, q * q * (3.0 - 2.0 * q))
		kn = lerpf(1.6, 0.05, minf(1.0, q * 1.4))
	else:
		var q := (k - 0.55) / 0.45
		th = lerpf(thru, thru * 0.3, q * q * (3.0 - 2.0 * q))
		kn = lerpf(0.05, 0.45, q)
	r[T] = r[T].lerp(Vector3(th, 0.0, -sd * 0.07), w)
	r[T + 1] = r[T + 1].lerp(Vector3(kn, 0.0, 0.0), w)
	r[T + 2] = r[T + 2].lerp(Vector3(0.45 + 0.2 * power if k > 0.38 else -0.15, 0.0, 0.0), w)
	r[P] = r[P].lerp(Vector3(-0.2, 0.0, -sd * 0.05), w)
	r[P + 1] = r[P + 1].lerp(Vector3(0.42, 0.0, 0.0), w)
	var lean := -0.24 * loft + 0.14 * low
	var arc := sin(k * PI)
	r[B_SPINE] = r[B_SPINE].lerp(Vector3(lean + 0.06, sd * 0.12 * arc, sd * 0.07), w)
	r[B_CHEST] = r[B_CHEST].lerp(Vector3(0.05, sd * 0.28 * arc * (0.5 + 0.5 * power), 0.0), w)
	r[arm_o] = r[arm_o].lerp(Vector3(-0.35, 0.0, -sd * (0.85 + 0.45 * power)), w)
	r[arm_o + 1] = r[arm_o + 1].lerp(Vector3(-0.45, 0.0, 0.0), w)
	r[arm_s] = r[arm_s].lerp(Vector3(0.45, 0.0, sd * 0.32), w)
	r[B_HEAD] = r[B_HEAD].lerp(Vector3(0.38 * (1.0 - loft * 0.6), 0.0, 0.0), w)
