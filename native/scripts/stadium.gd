class_name Stadium
## Gece stadyumu: saha, kaleler, ağlar, LED panolar, tribün seyircisi, ışık kuleleri.

const HX := 54.0
const HZ := 35.0
const GOAL_W := 3.66
const GOAL_H := 2.44
const GOAL_D := 2.2

static func _m(c: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

static func _box(root: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.material_override = mat
	root.add_child(mi)
	return mi

static var fan_colors: Array = []
static var night := false

static func build(root: Node3D, quality: int) -> Dictionary:
	var out := {}
	_environment(root, quality)
	_pitch(root)
	for side in [-1.0, 1.0]:
		_goal(root, side)
	out["crowd"] = _stands(root, quality)
	_boards(root)
	_flags(root)
	return out

static func _environment(root: Node3D, quality: int) -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	if night:
		sm.sky_top_color = Color(0.01, 0.02, 0.06)
		sm.sky_horizon_color = Color(0.09, 0.12, 0.2)
		sm.ground_horizon_color = Color(0.05, 0.06, 0.08)
		sm.ground_bottom_color = Color(0.01, 0.01, 0.02)
	else:
		sm.sky_top_color = Color(0.22, 0.42, 0.78)
		sm.sky_horizon_color = Color(0.68, 0.78, 0.9)
		sm.ground_horizon_color = Color(0.6, 0.66, 0.72)
		sm.ground_bottom_color = Color(0.3, 0.32, 0.35)
		sm.sun_angle_max = 20.0
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.48, 0.58) if night else Color(0.78, 0.84, 0.92)
	env.ambient_light_energy = 0.55 if night else 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = quality >= 1
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.fog_enabled = true
	env.fog_light_color = Color(0.12, 0.15, 0.22) if night else Color(0.72, 0.8, 0.9)
	env.fog_density = 0.0016 if night else 0.0009
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.0
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -32, 0)
	sun.light_color = Color(0.95, 0.97, 1.0) if night else Color(1.0, 0.97, 0.9)
	sun.light_energy = 0.95 if night else 1.45
	sun.shadow_enabled = quality >= 1
	sun.shadow_opacity = 0.75
	sun.directional_shadow_max_distance = 90.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if quality < 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	root.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-50, 150, 0)
	fill.light_color = Color(0.75, 0.82, 1.0)
	fill.light_energy = 0.45 if night else 0.3
	root.add_child(fill)

static func _pitch(root: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(HX * 2.0 + 16.0, HZ * 2.0 + 14.0)
	mi.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pitch.gdshader")
	if not night:
		mat.set_shader_parameter("g1", Color(0.105, 0.3, 0.055))
		mat.set_shader_parameter("g2", Color(0.088, 0.255, 0.048))
		mat.set_shader_parameter("checker", 0.1)
	else:
		mat.set_shader_parameter("checker", 0.06)
	mi.material_override = mat
	root.add_child(mi)
	_box(root, Vector3(HX * 2 + 40, 0.2, HZ * 2 + 40), Vector3(0, -0.12, 0), _m(Color(0.04, 0.05, 0.06) if night else Color(0.12, 0.28, 0.08)))

static func _goal(root: Node3D, side: float) -> void:
	var white := _m(Color(0.97, 0.97, 0.97), 0.3, 0.1)
	var x: float = side * HX
	for z in [-GOAL_W, GOAL_W]:
		var post := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.06
		cy.bottom_radius = 0.06
		cy.height = GOAL_H
		post.mesh = cy
		post.position = Vector3(x, GOAL_H * 0.5, z)
		post.material_override = white
		root.add_child(post)
		_box(root, Vector3(GOAL_D, 0.05, 0.05), Vector3(x + side * GOAL_D * 0.5, 0.03, z), white)
		_box(root, Vector3(0.05, GOAL_H * 0.9, 0.05), Vector3(x + side * GOAL_D, GOAL_H * 0.45, z), white)
	var bar := MeshInstance3D.new()
	var cb := CylinderMesh.new()
	cb.top_radius = 0.06
	cb.bottom_radius = 0.06
	cb.height = GOAL_W * 2 + 0.12
	bar.mesh = cb
	bar.rotation_degrees.x = 90
	bar.position = Vector3(x, GOAL_H, 0)
	bar.material_override = white
	root.add_child(bar)
	var net := ShaderMaterial.new()
	net.shader = load("res://shaders/net.gdshader")
	var planes := [
		[Vector3(0.01, GOAL_H * 0.9, GOAL_W * 2), Vector3(x + side * GOAL_D, GOAL_H * 0.45, 0)],
		[Vector3(GOAL_D, GOAL_H, 0.01), Vector3(x + side * GOAL_D * 0.5, GOAL_H * 0.5, -GOAL_W)],
		[Vector3(GOAL_D, GOAL_H, 0.01), Vector3(x + side * GOAL_D * 0.5, GOAL_H * 0.5, GOAL_W)],
		[Vector3(GOAL_D, 0.01, GOAL_W * 2), Vector3(x + side * GOAL_D * 0.5, GOAL_H, 0)],
	]
	for p in planes:
		_box(root, p[0], p[1], net)

static func _fan(rng: RandomNumberGenerator, palette: Array) -> Color:
	if fan_colors.size() > 0 and rng.randf() < 0.6:
		var w: int = 0 if rng.randf() < 0.62 or fan_colors.size() < 3 else 2
		if w == 0 and rng.randf() < 0.25 and fan_colors.size() > 1:
			w = 1
		return (fan_colors[w] as Color) * rng.randf_range(0.75, 1.1)
	return (palette[rng.randi() % palette.size()] as Color) * rng.randf_range(0.7, 1.1)

static func _stands(root: Node3D, quality: int) -> ShaderMaterial:
	var concrete := _m(Color(0.16, 0.17, 0.2) if night else Color(0.72, 0.74, 0.77), 0.9)
	var dark := _m(Color(0.05, 0.06, 0.08) if night else Color(0.2, 0.3, 0.45), 0.9)
	var roof := _m(Color(0.05, 0.06, 0.08) if night else Color(0.88, 0.9, 0.93), 0.6)
	var crowd_mat := ShaderMaterial.new()
	crowd_mat.shader = load("res://shaders/crowd.gdshader")
	var fan := CapsuleMesh.new()
	fan.radius = 0.22
	fan.height = 0.9
	fan.radial_segments = 6
	fan.rings = 2
	var palette := [Color(0.85, 0.85, 0.85), Color(0.12, 0.12, 0.14), Color(0.7, 0.1, 0.1), Color(0.1, 0.2, 0.6), Color(0.85, 0.7, 0.2), Color(0.2, 0.5, 0.3), Color(0.6, 0.45, 0.35), Color(0.3, 0.3, 0.35)]
	var tiers: int = [8, 12, 16][clampi(quality, 0, 2)]
	var density: float = [0.45, 0.75, 1.0][clampi(quality, 0, 2)]
	var transforms := []
	var colors := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	# Uzun kenarlar (z) ve kale arkaları (x)
	for s in [-1.0, 1.0]:
		for t in tiers:
			var dz: float = HZ + 8.0 + t * 1.1
			var y: float = 0.9 + t * 0.75
			_box(root, Vector3(HX * 2 + 24, 0.75, 1.1), Vector3(0, y - 0.38, s * dz), concrete if t % 2 == 0 else dark)
			var xi: float = -HX - 10.0
			while xi < HX + 10.0:
				if rng.randf() < density * 0.92:
					transforms.append(Transform3D(Basis().rotated(Vector3.UP, PI if s < 0 else 0.0), Vector3(xi + rng.randf_range(-0.15, 0.15), y + 0.42, s * dz)))
					colors.append(_fan(rng, palette))
				xi += 0.62
		for t in tiers:
			var dx: float = HX + 9.0 + t * 1.1
			var y: float = 0.9 + t * 0.75
			_box(root, Vector3(1.1, 0.75, HZ * 2 + 12), Vector3(s * dx, y - 0.38, 0), concrete if t % 2 == 0 else dark)
			var zi: float = -HZ - 4.0
			while zi < HZ + 4.0:
				if rng.randf() < density * 0.85:
					transforms.append(Transform3D(Basis().rotated(Vector3.UP, -s * PI * 0.5), Vector3(s * dx, y + 0.42, zi + rng.randf_range(-0.15, 0.15))))
					colors.append(_fan(rng, palette))
				zi += 0.62
		# Çatı ve ışık şeridi
		var top: float = 0.9 + tiers * 0.75 + 4.0
		_box(root, Vector3(HX * 2 + 30, 0.6, 14), Vector3(0, top, s * (HZ + 8 + tiers * 1.1)), roof)
		# Merdiven boşlukları (açık renk basamak şeritleri)
		var stair := _m(Color(0.85, 0.86, 0.88), 0.9)
		var xs: float = -HX
		while xs <= HX:
			_box(root, Vector3(1.6, tiers * 0.75, tiers * 1.1), Vector3(xs, 0.9 + tiers * 0.375 - 0.4, s * (HZ + 8.0 + tiers * 0.55)), stair)
			xs += 21.6
		var strip := _m(Color(1, 1, 1))
		strip.emission_enabled = true
		strip.emission = Color(0.85, 0.9, 1.0)
		strip.emission_energy_multiplier = 3.0 if night else 0.4
		_box(root, Vector3(HX * 2 + 20, 0.25, 0.6), Vector3(0, top - 0.4, s * (HZ + 6.5 + tiers * 0.6)), strip)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = fan
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = crowd_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)
	# Işık kuleleri
	var lamp := _m(Color(1, 1, 1))
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.97, 0.9)
	lamp.emission_energy_multiplier = 6.0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var base: Vector3 = Vector3(sx * (HX + 16), 0, sz * (HZ + 18))
			_box(root, Vector3(1.0, 34, 1.0), base + Vector3(0, 17, 0), concrete)
			var head := _box(root, Vector3(7, 3.2, 0.5), base + Vector3(0, 34, 0), lamp)
			head.look_at_from_position(head.position, Vector3(0, 0, 0), Vector3.UP)
			if quality >= 1 and night:
				var sp := SpotLight3D.new()
				sp.position = base + Vector3(0, 33, 0)
				sp.light_energy = 6.0
				sp.spot_range = 130.0
				sp.spot_angle = 38.0
				sp.light_color = Color(1.0, 0.97, 0.92)
				root.add_child(sp)
				sp.look_at(Vector3(-sx * 8, 0, -sz * 6), Vector3.UP)
	return crowd_mat

static func _boards(root: Node3D) -> void:
	var texts := ["DERBİ", "GECE MAÇI", "ANADOLU ENERJİ", "BOĞAZ TELEKOM", "DERBİ", "YILDIZ SPOR"]
	var cols := [[Color(0.05, 0.3, 0.9), Color(0.0, 0.8, 0.9)], [Color(0.9, 0.1, 0.15), Color(0.95, 0.6, 0.1)], [Color(0.1, 0.7, 0.3), Color(0.9, 0.9, 0.2)]]
	var i := 0
	for s in [-1.0, 1.0]:
		var x: float = -HX + 8.0
		while x < HX - 4.0:
			var mat := ShaderMaterial.new()
			mat.shader = load("res://shaders/board.gdshader")
			var c: Array = cols[i % cols.size()]
			mat.set_shader_parameter("c1", c[0])
			mat.set_shader_parameter("c2", c[1])
			_box(root, Vector3(15.6, 0.9, 0.15), Vector3(x + 7.8, 0.45, s * (HZ + 4.0)), mat)
			var lbl := Label3D.new()
			lbl.text = texts[i % texts.size()]
			lbl.font_size = 96
			lbl.pixel_size = 0.0062
			lbl.outline_size = 0
			lbl.modulate = Color(1, 1, 1)
			lbl.position = Vector3(x + 7.8, 0.47, s * (HZ + 4.0) - s * 0.09)
			lbl.rotation.y = 0.0 if s > 0 else PI
			lbl.rotation.y = PI if s > 0 else 0.0
			root.add_child(lbl)
			i += 1
			x += 16.0
	for s in [-1.0, 1.0]:
		for z in [-24.0, -12.0, 12.0, 24.0]:
			var mat := ShaderMaterial.new()
			mat.shader = load("res://shaders/board.gdshader")
			mat.set_shader_parameter("c1", Color(0.05, 0.1, 0.4))
			mat.set_shader_parameter("c2", Color(0.0, 0.6, 0.9))
			_box(root, Vector3(0.15, 0.9, 10.0), Vector3(s * (HX + 4.0), 0.45, z), mat)

static func _flags(root: Node3D) -> void:
	var pole := _m(Color(0.95, 0.95, 0.9))
	var flag := _m(Color(1.0, 0.85, 0.1))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(root, Vector3(0.04, 1.5, 0.04), Vector3(sx * HX, 0.75, sz * HZ), pole)
			_box(root, Vector3(0.02, 0.3, 0.4), Vector3(sx * HX, 1.35, sz * HZ - sz * 0.2), flag)
	# Yedek kulübeleri
	var bench := _m(Color(0.1, 0.12, 0.16), 0.5, 0.3)
	var glass := _m(Color(0.6, 0.75, 0.9, 0.35), 0.1)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for x in [-14.0, 14.0]:
		_box(root, Vector3(8, 0.5, 1.4), Vector3(x, 0.25, HZ + 2.6), bench)
		_box(root, Vector3(8, 1.8, 0.05), Vector3(x, 1.2, HZ + 3.3), glass)
