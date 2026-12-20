extends Node3D
# Cafeteria exterior -> interior, ONE continuous world. HERO quality, built by code.
# Camera: street wide -> storefront -> through OPEN door -> between tables -> mother -> look back to street.
# Characters: drawn sprites, feet planted y=0 + contact shadow. No rig. Creative life: light shafts,
# steam, dust motes, cat, pigeons, string lights, hanging plants, chalk art, pastry colors.
var cam: Camera3D
var t := 0.0
var frames := 0
var still_at := -1.0
var still_out := ""
var still_idx := 0
var from_frame := 0
var to_frame := 300
var frame_idx := 0
var still_times := [0.7, 2.2, 3.8, 5.2, 6.6, 8.0, 9.4]
const DUR := 10.0
var MAT := {}
var _cache := {}
var chars: Array = []
var steam: Array = []
var motes: Array = []
var pigeons: Array = []
var cat_tail: Node3D
var cat_body: Node3D
var hang_plants: Array = []
var bulbs: Array = []
var door_panel: Node3D

func hashf(a: int, b: int) -> float:
	var n := sin(float(a * 127 + b * 311) * 12.9898) * 43758.5453
	return n - floor(n)

func std(c: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [c.to_html(), rough, metal]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	_cache[key] = m
	return m

func pbr(id: String, uv := Vector2.ONE, tint := Color.WHITE, height := false) -> StandardMaterial3D:
	var base := "res://assets/pbr/" + id
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(base + "_diff_2k.jpg")
	m.albedo_color = tint
	m.set("texture_repeat", 1)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.uv1_scale = Vector3(uv.x, uv.y, 1.0)
	m.normal_enabled = true
	m.normal_texture = load(base + "_nor_gl_2k.jpg")
	m.roughness = 1.0
	m.roughness_texture = load(base + "_rough_2k.jpg")
	m.ao_enabled = true
	m.ao_texture = load(base + "_ao_2k.jpg")
	m.ao_light_affect = 0.6
	if height:
		m.heightmap_enabled = true
		m.heightmap_texture = load(base + "_disp_2k.jpg")
		m.heightmap_deep_parallax = true
		m.heightmap_min_layers = 4
		m.heightmap_max_layers = 16
		m.heightmap_scale = 3.0
	return m

func emissive(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.roughness = 0.4
	return m

func alpha_mat(c: Color, unshaded := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = false
	return m

func box(parent: Node3D, pos: Vector3, size: Vector3, m: Material, rot := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	b.material = m
	mi.mesh = b
	mi.position = pos
	mi.rotation_degrees = rot
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func cyl(parent: Node3D, pos: Vector3, r: float, h: float, m: Material, rot := Vector3.ZERO, seg := 20, r_top := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = r if r_top < 0.0 else r_top
	cy.bottom_radius = r
	cy.height = h
	cy.radial_segments = seg
	cy.material = m
	mi.mesh = cy
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

func sph(parent: Node3D, pos: Vector3, dia: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 20
	s.rings = 14
	s.material = m
	mi.mesh = s
	mi.position = pos
	mi.scale = dia
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

func torus(parent: Node3D, pos: Vector3, inner: float, outer: float, m: Material, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var to := TorusMesh.new()
	to.inner_radius = inner
	to.outer_radius = outer
	to.rings = 36
	to.ring_segments = 10
	to.material = m
	mi.mesh = to
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi

func beam(parent: Node3D, a: Vector3, b: Vector3, r: float, m: Material, seg := 6) -> MeshInstance3D:
	var d := b - a
	var len := d.length()
	var mi := cyl(parent, (a + b) * 0.5, r, len, m, Vector3.ZERO, seg)
	if len > 0.001:
		var q := Quaternion(Vector3.UP, d.normalized())
		mi.transform = Transform3D(Basis(q), (a + b) * 0.5)
	return mi

func label(parent: Node3D, text: String, pos: Vector3, size_px: int, col: Color, rot := Vector3.ZERO) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size_px
	l.pixel_size = 0.004
	l.modulate = col
	l.outline_size = 6
	l.outline_modulate = Color(0, 0, 0, 0.55)
	l.position = pos
	l.rotation_degrees = rot
	parent.add_child(l)
	return l

func model(parent: Node3D, path: String, pos: Vector3, rot_y: float, scl := 1.0) -> Node3D:
	var ps: PackedScene = load(path)
	var inst: Node3D = ps.instantiate()
	inst.position = pos
	inst.rotation_degrees.y = rot_y
	inst.scale = Vector3.ONE * scl
	parent.add_child(inst)
	return inst

# ---------- creative props ----------
func foliage(parent: Node3D, pos: Vector3, s: float, seed: int) -> void:
	var greens := [Color(0.10, 0.28, 0.13), Color(0.14, 0.36, 0.16), Color(0.20, 0.42, 0.19), Color(0.08, 0.24, 0.14)]
	for i in range(7):
		var a := hashf(seed, i) * TAU
		var rr := hashf(seed + 9, i) * 0.55 * s
		var p := pos + Vector3(cos(a) * rr, (hashf(seed + 3, i) - 0.25) * 0.55 * s, sin(a) * rr)
		var d := s * (0.55 + hashf(seed + 5, i) * 0.5)
		sph(parent, p, Vector3(d, d * 0.82, d), std(greens[i % 4], 0.95), Vector3(0, a * 40.0, 0))
	# tiny flowers
	var fcols := [Color(0.92, 0.35, 0.45), Color(0.98, 0.75, 0.30), Color(0.95, 0.92, 0.88)]
	for i in range(6):
		var a := hashf(seed + 31, i) * TAU
		sph(parent, pos + Vector3(cos(a) * 0.62 * s, 0.28 * s + hashf(seed, i + 40) * 0.3 * s, sin(a) * 0.62 * s),
			Vector3.ONE * 0.09 * s, std(fcols[i % 3], 0.7))

func planter(parent: Node3D, pos: Vector3, s := 1.0, seed := 1) -> void:
	cyl(parent, pos + Vector3(0, 0.26 * s, 0), 0.34 * s, 0.52 * s, std(Color(0.62, 0.34, 0.24), 0.9), Vector3.ZERO, 16, 0.40 * s)
	cyl(parent, pos + Vector3(0, 0.54 * s, 0), 0.42 * s, 0.09 * s, std(Color(0.68, 0.38, 0.27), 0.9), Vector3.ZERO, 16)
	foliage(parent, pos + Vector3(0, 0.85 * s, 0), 0.85 * s, seed)

func hanging_plant(parent: Node3D, pos: Vector3, seed: int) -> void:
	var g := Node3D.new()
	g.position = pos
	parent.add_child(g)
	beam(g, Vector3(0, 0.85, 0), Vector3(0, 0.12, 0), 0.012, MAT["iron"], 5)
	cyl(g, Vector3(0, 0, 0), 0.20, 0.26, std(Color(0.55, 0.30, 0.22), 0.9), Vector3.ZERO, 14, 0.25)
	foliage(g, Vector3(0, 0.22, 0), 0.55, seed)
	# trailing vines
	for i in range(5):
		var a := i * TAU / 5.0 + hashf(seed, i)
		var top := Vector3(cos(a) * 0.20, 0.10, sin(a) * 0.20)
		var bot := top + Vector3(cos(a) * 0.14, -0.55 - hashf(seed + 7, i) * 0.4, sin(a) * 0.14)
		beam(g, top, bot, 0.016, std(Color(0.20, 0.44, 0.22), 0.95), 5)
		for j in range(3):
			sph(g, top.lerp(bot, 0.3 + j * 0.3), Vector3(0.11, 0.07, 0.11), std(Color(0.26, 0.52, 0.26), 0.95))
	hang_plants.append([g, hashf(seed, 99) * TAU])

func cup(parent: Node3D, pos: Vector3, col: Color, with_steam := true) -> void:
	cyl(parent, pos + Vector3(0, 0.012, 0), 0.085, 0.018, std(Color(0.94, 0.92, 0.88), 0.35), Vector3.ZERO, 18)
	cyl(parent, pos + Vector3(0, 0.055, 0), 0.052, 0.075, std(col, 0.30), Vector3.ZERO, 18, 0.062)
	cyl(parent, pos + Vector3(0, 0.090, 0), 0.055, 0.010, std(Color(0.30, 0.17, 0.10), 0.25), Vector3.ZERO, 18)
	torus(parent, pos + Vector3(0.075, 0.055, 0), 0.020, 0.042, std(col, 0.30), Vector3(0, 90, 0))
	if with_steam:
		for i in range(3):
			var sp := sph(parent, pos + Vector3(0, 0.16 + i * 0.10, 0), Vector3(0.05, 0.09, 0.05),
				alpha_mat(Color(1, 1, 1, 0.20)), Vector3.ZERO)
			sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			steam.append([sp, pos + Vector3(0, 0.13, 0), hashf(int(pos.x * 37), i) * TAU + i * 2.1])

func pastry(parent: Node3D, pos: Vector3, kind: int) -> void:
	# colorful little cakes / croissants / macarons on a plate
	cyl(parent, pos + Vector3(0, 0.010, 0), 0.11, 0.016, std(Color(0.95, 0.93, 0.90), 0.35), Vector3.ZERO, 20)
	match kind % 4:
		0: # strawberry cake slice stack
			cyl(parent, pos + Vector3(0, 0.055, 0), 0.075, 0.07, std(Color(0.98, 0.88, 0.78), 0.8), Vector3.ZERO, 18)
			cyl(parent, pos + Vector3(0, 0.095, 0), 0.077, 0.018, std(Color(0.94, 0.45, 0.55), 0.6), Vector3.ZERO, 18)
			sph(parent, pos + Vector3(0, 0.125, 0), Vector3(0.045, 0.055, 0.045), std(Color(0.85, 0.12, 0.20), 0.45))
		1: # croissant crescent
			torus(parent, pos + Vector3(0, 0.045, 0), 0.045, 0.105, std(Color(0.82, 0.55, 0.28), 0.85),
				Vector3(90, 0, 25), Vector3(1, 1, 0.62))
			sph(parent, pos + Vector3(0, 0.055, 0), Vector3(0.11, 0.075, 0.09), std(Color(0.88, 0.62, 0.34), 0.85))
		2: # macarons
			var cols := [Color(0.55, 0.85, 0.65), Color(0.96, 0.62, 0.75), Color(0.98, 0.85, 0.45)]
			for i in range(3):
				var p := pos + Vector3(-0.05 + i * 0.05, 0.035 + (0.028 if i == 1 else 0.0), 0.02 * ((i % 2) * 2 - 1))
				cyl(parent, p, 0.032, 0.030, std(cols[i], 0.7), Vector3.ZERO, 14)
				cyl(parent, p, 0.033, 0.008, std(Color(0.98, 0.96, 0.92), 0.7), Vector3.ZERO, 14)
		3: # chocolate eclair
			sph(parent, pos + Vector3(0, 0.045, 0), Vector3(0.20, 0.075, 0.085), std(Color(0.88, 0.68, 0.44), 0.8))
			sph(parent, pos + Vector3(0, 0.062, 0), Vector3(0.19, 0.055, 0.078), std(Color(0.32, 0.16, 0.10), 0.45))

func cafe_table(parent: Node3D, pos: Vector3, seed: int, top_col := Color(0.93, 0.90, 0.85)) -> void:
	cyl(parent, pos + Vector3(0, 0.03, 0), 0.30, 0.05, MAT["iron"], Vector3.ZERO, 18)
	cyl(parent, pos + Vector3(0, 0.38, 0), 0.035, 0.72, MAT["iron"], Vector3.ZERO, 10)
	cyl(parent, pos + Vector3(0, 0.75, 0), 0.46, 0.045, std(top_col, 0.35), Vector3.ZERO, 26)
	cyl(parent, pos + Vector3(0, 0.725, 0), 0.47, 0.02, MAT["brass"], Vector3.ZERO, 26)
	cup(parent, pos + Vector3(0.20, 0.775, 0.10), [Color(0.85, 0.25, 0.22), Color(0.15, 0.45, 0.50), Color(0.95, 0.92, 0.88)][seed % 3])
	pastry(parent, pos + Vector3(-0.18, 0.775, -0.12), seed)
	# tiny vase flower
	cyl(parent, pos + Vector3(-0.05, 0.83, 0.22), 0.035, 0.12, std(Color(0.35, 0.60, 0.62), 0.3), Vector3.ZERO, 10, 0.025)
	beam(parent, pos + Vector3(-0.05, 0.88, 0.22), pos + Vector3(-0.02, 1.06, 0.24), 0.008, std(Color(0.25, 0.5, 0.28), 0.9), 5)
	sph(parent, pos + Vector3(-0.02, 1.09, 0.24), Vector3(0.075, 0.075, 0.075), std(Color(0.94, 0.42, 0.52), 0.7))

func chair(parent: Node3D, pos: Vector3, rot_y: float) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation_degrees.y = rot_y
	parent.add_child(g)
	var wood: Material = MAT["chair_wood"]
	cyl(g, Vector3(0, 0.46, 0), 0.21, 0.04, wood, Vector3.ZERO, 18)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			cyl(g, Vector3(sx * 0.16, 0.23, sz * 0.16), 0.022, 0.46, wood, Vector3(sz * 4, 0, -sx * 4), 8)
	# bentwood back: torus arc + posts
	torus(g, Vector3(0, 0.82, -0.20), 0.16, 0.215, wood, Vector3(90, 0, 0), Vector3(1, 1, 1.15))
	for sx in [-1.0, 1.0]:
		cyl(g, Vector3(sx * 0.18, 0.62, -0.20), 0.020, 0.36, wood, Vector3.ZERO, 8)

func pendant(parent: Node3D, pos: Vector3, with_light := true) -> void:
	beam(parent, pos + Vector3(0, 0.95, 0), pos + Vector3(0, 0.14, 0), 0.012, MAT["iron"], 5)
	cyl(parent, pos, 0.30, 0.26, MAT["green_enamel"], Vector3.ZERO, 22, 0.07)
	sph(parent, pos + Vector3(0, -0.10, 0), Vector3(0.13, 0.16, 0.13), emissive(Color(1.0, 0.78, 0.45), 2.4))
	if with_light:
		var o := OmniLight3D.new()
		o.position = pos + Vector3(0, -0.18, 0)
		o.light_color = Color(1.0, 0.74, 0.46)
		o.light_energy = 1.35
		o.omni_range = 6.5
		o.omni_attenuation = 1.15
		parent.add_child(o)

func string_lights(parent: Node3D, a: Vector3, b: Vector3, sag: float, n: int, seed: int) -> void:
	var prev := a
	for i in range(1, 13):
		var f := float(i) / 12.0
		var p := a.lerp(b, f)
		p.y -= sin(f * PI) * sag
		beam(parent, prev, p, 0.012, MAT["iron"], 5)
		prev = p
	var cols := [Color(1.0, 0.72, 0.38), Color(1.0, 0.55, 0.42), Color(0.65, 0.85, 0.95), Color(1.0, 0.85, 0.50)]
	for i in range(n):
		var f := (float(i) + 0.5) / float(n)
		var p := a.lerp(b, f)
		p.y -= sin(f * PI) * sag + 0.13
		beam(parent, p + Vector3(0, 0.13, 0), p + Vector3(0, 0.03, 0), 0.008, MAT["iron"], 4)
		var bulb := sph(parent, p, Vector3(0.075, 0.095, 0.075), emissive(cols[(i + seed) % 4], 1.9))
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bulbs.append([bulb, hashf(seed, i) * TAU])

func cat(parent: Node3D, pos: Vector3, rot_y: float) -> void:
	# sleeping ginger cat curled on windowsill, tail tip flicks, body breathes
	var g := Node3D.new()
	g.position = pos
	g.rotation_degrees.y = rot_y
	parent.add_child(g)
	cat_body = Node3D.new()
	g.add_child(cat_body)
	var fur := std(Color(0.88, 0.55, 0.28), 0.95)
	var fur2 := std(Color(0.94, 0.68, 0.42), 0.95)
	sph(cat_body, Vector3(0, 0.11, 0), Vector3(0.52, 0.26, 0.44), fur)          # curled body
	sph(cat_body, Vector3(0.20, 0.10, 0.14), Vector3(0.30, 0.24, 0.30), fur2)   # head resting
	for sx in [-1.0, 1.0]: # ears
		cyl(cat_body, Vector3(0.20 + sx * 0.085, 0.245, 0.10), 0.012, 0.10, fur, Vector3(0, 0, sx * 14), 8, 0.055)
	sph(cat_body, Vector3(0.30, 0.055, 0.26), Vector3(0.20, 0.09, 0.13), fur2)  # paw
	# stripes
	for i in range(3):
		torus(cat_body, Vector3(-0.12 + i * 0.13, 0.12, 0), 0.17, 0.215, std(Color(0.72, 0.40, 0.20), 0.95),
			Vector3(0, 90, 0), Vector3(1, 0.72, 1))
	cat_tail = Node3D.new()
	cat_tail.position = Vector3(-0.24, 0.08, -0.10)
	g.add_child(cat_tail)
	var prev := Vector3.ZERO
	for i in range(1, 6):
		var f := float(i) / 5.0
		var p := Vector3(-0.10 * sin(f * 2.2), 0.02 + f * 0.05, -0.34 * f + 0.16 * f * f)
		beam(cat_tail, prev, p, 0.035 - f * 0.012, fur, 8)
		prev = p
	sph(cat_tail, prev, Vector3(0.07, 0.07, 0.07), fur2)

func pigeon(parent: Node3D, pos: Vector3, rot_y: float, seed: int) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation_degrees.y = rot_y
	parent.add_child(g)
	var grey := std(Color(0.55, 0.58, 0.64), 0.9)
	var dark := std(Color(0.34, 0.37, 0.44), 0.9)
	sph(g, Vector3(0, 0.16, 0), Vector3(0.34, 0.26, 0.24), grey, Vector3(0, 0, -8))
	sph(g, Vector3(0.16, 0.30, 0), Vector3(0.15, 0.15, 0.14), std(Color(0.30, 0.48, 0.52), 0.7)) # iridescent neck
	cyl(g, Vector3(0.26, 0.30, 0), 0.012, 0.09, std(Color(0.25, 0.22, 0.20), 0.8), Vector3(0, 0, 90), 6, 0.028)
	box(g, Vector3(-0.24, 0.15, 0), Vector3(0.24, 0.03, 0.16), dark, Vector3(0, 0, 14), false)
	for sx in [-1.0, 1.0]:
		beam(g, Vector3(0.03, 0.08, sx * 0.05), Vector3(0.03, 0.0, sx * 0.05), 0.011, std(Color(0.85, 0.40, 0.35), 0.8), 5)
	pigeons.append([g, pos, rot_y, hashf(seed, 7) * TAU])

func bicycle(parent: Node3D, pos: Vector3, rot_y: float) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation_degrees.y = rot_y
	parent.add_child(g)
	var frame := std(Color(0.14, 0.42, 0.46), 0.35, 0.4)
	for wx in [-0.52, 0.52]:
		torus(g, Vector3(wx, 0.34, 0), 0.30, 0.345, std(Color(0.12, 0.12, 0.13), 0.8), Vector3(0, 90, 0))
		torus(g, Vector3(wx, 0.34, 0), 0.285, 0.305, MAT["brass"], Vector3(0, 90, 0))
		for si in range(6):
			var a := si * PI / 3.0
			beam(g, Vector3(wx, 0.34, 0), Vector3(wx + cos(a) * 0.29, 0.34 + sin(a) * 0.29, 0), 0.006, MAT["brass"], 4)
	beam(g, Vector3(-0.52, 0.34, 0), Vector3(-0.14, 0.86, 0), 0.026, frame, 8)
	beam(g, Vector3(-0.14, 0.86, 0), Vector3(0.38, 0.82, 0), 0.026, frame, 8)
	beam(g, Vector3(0.38, 0.82, 0), Vector3(0.52, 0.34, 0), 0.026, frame, 8)
	beam(g, Vector3(0.38, 0.82, 0), Vector3(-0.02, 0.36, 0), 0.026, frame, 8)
	beam(g, Vector3(-0.02, 0.36, 0), Vector3(-0.14, 0.86, 0), 0.026, frame, 8)
	beam(g, Vector3(-0.02, 0.36, 0), Vector3(-0.52, 0.34, 0), 0.020, frame, 8)
	sph(g, Vector3(-0.17, 0.90, 0), Vector3(0.30, 0.07, 0.17), std(Color(0.42, 0.26, 0.16), 0.8)) # saddle
	beam(g, Vector3(0.38, 0.82, 0), Vector3(0.34, 0.98, 0), 0.022, MAT["iron"], 8)
	beam(g, Vector3(0.34, 0.98, -0.24), Vector3(0.34, 0.98, 0.24), 0.018, MAT["iron"], 8)
	# front basket with baguettes + flowers
	box(g, Vector3(0.58, 0.72, 0), Vector3(0.30, 0.26, 0.40), std(Color(0.66, 0.50, 0.32), 0.95))
	for i in range(2):
		cyl(g, Vector3(0.56, 1.02, -0.09 + i * 0.18), 0.045, 0.55, std(Color(0.86, 0.64, 0.36), 0.85), Vector3(18, 0, -24), 10, 0.030)
	foliage(g, Vector3(0.58, 0.92, 0.10), 0.34, 77)

func character(parent: Node3D, tex_path: String, pos: Vector3, height_m: float, feet_frac: float, rot_y: float, phase: float) -> void:
	var s := Sprite3D.new()
	s.texture = load(tex_path)
	var th := float(s.texture.get_height())
	s.pixel_size = height_m / th
	var center_y := (feet_frac - 0.5) * height_m
	s.position = Vector3(pos.x, center_y, pos.z)
	s.rotation_degrees.y = rot_y
	s.shaded = true
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	parent.add_child(s)
	var disc := cyl(parent, Vector3(pos.x, 0.012, pos.z), 0.34, 0.014, alpha_mat(Color(0.08, 0.05, 0.03, 0.40)), Vector3.ZERO, 26)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.scale = Vector3(1.25, 1, 0.72)
	chars.append([s, center_y, phase])

func window_unit(parent: Node3D, cx: float, w: float, sill := 0.55, top := 3.05) -> void:
	# green framed glass window in facade plane z=0, interior visible through it
	var h := top - sill
	var glass := box(parent, Vector3(cx, sill + h / 2, 0), Vector3(w, h, 0.04), MAT["glass"], Vector3.ZERO, false)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# frame
	box(parent, Vector3(cx, top + 0.05, 0), Vector3(w + 0.16, 0.10, 0.16), MAT["green_wood"])
	box(parent, Vector3(cx, sill - 0.04, 0.03), Vector3(w + 0.22, 0.09, 0.26), MAT["green_wood"]) # sill ledge
	for sx in [-1.0, 1.0]:
		box(parent, Vector3(cx + sx * (w / 2 + 0.04), sill + h / 2, 0), Vector3(0.09, h + 0.1, 0.16), MAT["green_wood"])
	# muntins
	for i in range(1, 4):
		box(parent, Vector3(cx - w / 2 + w * i / 4.0, sill + h / 2, 0.01), Vector3(0.045, h, 0.06), MAT["green_wood"])
	box(parent, Vector3(cx, sill + h * 0.66, 0.01), Vector3(w, 0.045, 0.06), MAT["green_wood"])
	# warm glow plane deep inside handled by interior; faint reflection streak
	var streak := box(parent, Vector3(cx - w * 0.22, sill + h * 0.58, 0.045), Vector3(w * 0.16, h * 0.72, 0.01),
		alpha_mat(Color(1.0, 0.85, 0.62, 0.10)), Vector3(0, 0, 12), false)
	streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func awning(parent: Node3D, cx: float, w: float) -> void:
	var g := Node3D.new()
	g.position = Vector3(cx, 3.18, 0)
	parent.add_child(g)
	var a := box(g, Vector3(0, -0.28, 0.78), Vector3(w, 0.05, 1.72), MAT["awning_red"], Vector3(24, 0, 0))
	# scalloped valance
	for i in range(int(w / 0.42)):
		var x := -w / 2 + 0.21 + i * 0.42
		cyl(g, Vector3(x, -0.62, 1.52), 0.21, 0.30, MAT["awning_red"], Vector3(0, 0, 90), 14)
	box(g, Vector3(0, -0.48, 1.52), Vector3(w, 0.30, 0.04), MAT["awning_red"])
	for sx in [-1.0, 1.0]:
		beam(g, Vector3(sx * (w / 2 - 0.1), -0.55, 1.45), Vector3(sx * (w / 2 - 0.1), 0.25, 0.05), 0.022, MAT["iron"], 6)

func _ready() -> void:
	var start_ms := Time.get_ticks_msec()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--still="):
			still_at = float(arg.trim_prefix("--still="))
		if arg.begins_with("--out="):
			still_out = arg.trim_prefix("--out=")
		if arg.begins_with("--from-frame="):
			from_frame = int(arg.trim_prefix("--from-frame="))
		if arg.begins_with("--to-frame="):
			to_frame = int(arg.trim_prefix("--to-frame="))

	MAT["cobble"] = pbr("cobblestone_floor_02", Vector2(16, 10), Color(1.03, 0.97, 0.90), true)
	MAT["sidewalk"] = pbr("square_cobblestone", Vector2(14, 4), Color(1.0, 0.96, 0.90), true)
	MAT["stone"] = pbr("sandstone_blocks_08", Vector2(3.2, 1.6))
	MAT["plaster_ochre"] = pbr("yellow_plaster", Vector2(3, 2.4), Color(0.99, 0.91, 0.79))
	MAT["plaster_cream"] = pbr("painted_plaster_wall", Vector2(3, 2.4), Color(1.0, 0.94, 0.84))
	MAT["plaster_blue"] = pbr("painted_plaster_wall", Vector2(3, 2.4), Color(0.72, 0.82, 0.90))
	MAT["slate"] = pbr("roof_slates_02", Vector2(5, 3))
	MAT["green_wood"] = pbr("dark_paneled_wood", Vector2(1.8, 1.4), Color(0.78, 1.95, 1.08))
	MAT["dark_wood"] = pbr("dark_paneled_wood", Vector2(1.6, 1.2), Color(0.82, 0.75, 0.68))
	MAT["floor_wood"] = pbr("weathered_brown_planks", Vector2(6, 5), Color(1.02, 0.88, 0.74))
	MAT["chair_wood"] = pbr("weathered_brown_planks", Vector2(1, 1), Color(0.92, 0.76, 0.60))
	MAT["counter_wood"] = pbr("dark_paneled_wood", Vector2(3, 1), Color(0.70, 0.62, 0.55))
	MAT["awning_red"] = pbr("denim_fabric", Vector2(4, 1.4), Color(1.25, 0.42, 0.40))
	MAT["iron"] = std(Color(0.10, 0.10, 0.11), 0.48, 0.75)
	MAT["brass"] = std(Color(0.78, 0.58, 0.26), 0.32, 0.85)
	MAT["green_enamel"] = std(Color(0.10, 0.34, 0.26), 0.35, 0.25)
	MAT["cream_wall"] = std(Color(0.94, 0.87, 0.74), 0.95)
	MAT["sage_wall"] = std(Color(0.62, 0.72, 0.62), 0.95)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.75, 0.86, 0.88, 0.16)
	glass.roughness = 0.06
	glass.metallic = 0.35
	MAT["glass"] = glass

	# ---- environment: golden hour street, warm interior ----
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_m := ProceduralSkyMaterial.new()
	sky_m.sky_top_color = Color(0.16, 0.36, 0.68)
	sky_m.sky_horizon_color = Color(0.98, 0.68, 0.42)
	sky_m.ground_bottom_color = Color(0.20, 0.18, 0.16)
	sky_m.ground_horizon_color = Color(0.85, 0.58, 0.40)
	sky_m.sun_angle_max = 16.0
	sky_m.sun_curve = 0.05
	sky.sky_material = sky_m
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.background_energy_multiplier = 0.92
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.63, 0.70)
	env.ambient_light_energy = 0.42
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.06
	env.glow_enabled = true
	env.glow_bloom = 0.06
	env.fog_enabled = true
	env.fog_light_color = Color(0.92, 0.68, 0.48)
	env.fog_density = 0.0016
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.20
	env.adjustment_contrast = 1.05
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, -24, 0) # low sun in street, shafts through windows into cafe
	sun.light_color = Color(1.0, 0.68, 0.40)
	sun.light_energy = 1.85
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-40, 130, 0)
	fill.light_color = Color(0.60, 0.70, 0.92)
	fill.light_energy = 0.26
	fill.shadow_enabled = false
	add_child(fill)
	# warm interior bounce so inside never reads dark
	var bounce := OmniLight3D.new()
	bounce.position = Vector3(0, 2.9, -4.6)
	bounce.light_color = Color(1.0, 0.76, 0.52)
	bounce.light_energy = 0.85
	bounce.omni_range = 11.0
	bounce.omni_attenuation = 0.85
	add_child(bounce)

	var root := Node3D.new()
	add_child(root)

	# ================= STREET =================
	box(root, Vector3(0, -0.28, 9.5), Vector3(36, 0.55, 13), MAT["cobble"])                 # cobble street
	box(root, Vector3(0, -0.10, 2.05), Vector3(36, 0.20, 4.1), MAT["sidewalk"])             # sidewalk top y=0
	box(root, Vector3(0, -0.06, 4.18), Vector3(36, 0.13, 0.22), MAT["stone"])               # curb
	# puddle with sunset glint
	var pud := cyl(root, Vector3(-2.4, 0.012, 5.6), 0.62, 0.018, emissive(Color(0.55, 0.38, 0.30), 0.35), Vector3.ZERO, 28)
	pud.scale = Vector3(1.6, 1, 0.8)
	pud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cyl(root, Vector3(4.6, 0.012, 6.4), 0.40, 0.025, MAT["iron"], Vector3.ZERO, 24)        # manhole

	# ================= BUILDING SHELL =================
	# Cafe occupies x -6..6, facade z=0, interior z 0..-9.5, ceiling 3.7
	# facade ground floor: pillars between openings (windows + door at x=1.6 w=1.5)
	# openings: win A cx=-3.4 w=4.2 (-5.5..-1.3), win B cx=-0.1 w=1.6 (-0.9..0.7), door 0.85..2.35, win C cx=4.1 w=3.0 (2.6..5.6)
	var facade_segs := [[-6.0, -5.5], [-1.3, -0.9], [0.7, 0.85], [2.35, 2.6], [5.6, 6.0]]
	for seg in facade_segs:
		var x0: float = seg[0]
		var x1: float = seg[1]
		box(root, Vector3((x0 + x1) / 2, 1.85, 0), Vector3(x1 - x0, 3.7, 0.35), MAT["green_wood"])
	# below-window panels + header above openings
	for op in [[-3.4, 4.2], [-0.1, 1.6], [4.1, 3.0]]:
		box(root, Vector3(op[0], 0.27, 0), Vector3(op[1], 0.55, 0.32), MAT["green_wood"])
		box(root, Vector3(op[0], 0.27, 0.10), Vector3(op[1] - 0.3, 0.34, 0.06), MAT["dark_wood"])
	box(root, Vector3(0, 3.38, 0), Vector3(12, 0.65, 0.35), MAT["green_wood"])              # header band
	box(root, Vector3(0, 3.72, 0.06), Vector3(12.3, 0.14, 0.55), MAT["dark_wood"])          # cornice
	# sign
	box(root, Vector3(-0.6, 3.38, 0.22), Vector3(5.6, 0.58, 0.08), std(Color(0.07, 0.22, 0.17), 0.6))
	label(root, "Le Petit Coin", Vector3(-0.6, 3.38, 0.28), 92, Color(0.98, 0.82, 0.48))
	label(root, "CAFE", Vector3(3.6, 3.38, 0.28), 64, Color(0.98, 0.82, 0.48))
	window_unit(root, -3.4, 4.2)
	window_unit(root, -0.1, 1.6)
	window_unit(root, 4.1, 3.0)
	awning(root, -3.4, 4.5)
	awning(root, 4.1, 3.3)
	awning(root, -0.1, 1.9)
	# OPEN door: panel swung inward against wall, camera passes x=1.6 clean
	door_panel = Node3D.new()
	door_panel.position = Vector3(2.35, 0, 0)
	door_panel.rotation_degrees.y = 118
	root.add_child(door_panel)
	box(door_panel, Vector3(-0.72, 1.45, 0), Vector3(1.44, 2.9, 0.07), MAT["green_wood"])
	var dglass := box(door_panel, Vector3(-0.72, 1.95, 0), Vector3(1.05, 1.55, 0.03), MAT["glass"], Vector3.ZERO, false)
	dglass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box(door_panel, Vector3(-0.72, 0.55, 0.05), Vector3(1.05, 0.75, 0.04), MAT["dark_wood"])
	sph(door_panel, Vector3(-1.28, 1.35, 0.10), Vector3(0.09, 0.09, 0.09), MAT["brass"])
	box(root, Vector3(1.6, 3.02, 0), Vector3(1.66, 0.16, 0.4), MAT["green_wood"])           # door header
	box(root, Vector3(1.6, 0.025, 0.35), Vector3(1.7, 0.05, 1.1), MAT["stone"])            # threshold step
	# upper floors (ochre plaster, shuttered windows, balconies, flower boxes)
	box(root, Vector3(0, 6.55, -0.55), Vector3(12, 5.7, 1.1), MAT["plaster_ochre"])
	for fl in range(2):
		var wy := 5.15 + fl * 2.75
		for i in range(5):
			var wx := -4.8 + i * 2.4
			box(root, Vector3(wx, wy, 0.02), Vector3(1.05, 1.75, 0.10), std(Color(0.16, 0.22, 0.30), 0.15, 0.4))
			box(root, Vector3(wx, wy, 0.08), Vector3(0.05, 1.75, 0.05), MAT["cream_wall"], Vector3.ZERO, false)
			box(root, Vector3(wx, wy + 0.92, 0.06), Vector3(1.25, 0.10, 0.16), MAT["cream_wall"])
			for sx in [-1.0, 1.0]:
				box(root, Vector3(wx + sx * 0.78, wy, 0.03), Vector3(0.42, 1.75, 0.06), MAT["green_enamel"])
				for sl in range(5):
					box(root, Vector3(wx + sx * 0.78, wy - 0.64 + sl * 0.32, 0.07), Vector3(0.36, 0.05, 0.03), std(Color(0.07, 0.26, 0.20), 0.8), Vector3.ZERO, false)
			if fl == 0: # balcony rail + flower box
				for bi in range(9):
					cyl(root, Vector3(wx - 0.62 + bi * 0.155, wy - 0.72, 0.42), 0.016, 0.55, MAT["iron"], Vector3.ZERO, 6)
				beam(root, Vector3(wx - 0.68, wy - 0.45, 0.42), Vector3(wx + 0.68, wy - 0.45, 0.42), 0.025, MAT["iron"], 6)
				box(root, Vector3(wx, wy - 1.02, 0.30), Vector3(1.35, 0.24, 0.34), MAT["dark_wood"])
				foliage(root, Vector3(wx, wy - 0.82, 0.30), 0.62, 40 + i)
	# roof
	box(root, Vector3(0, 9.75, -1.5), Vector3(12.6, 0.22, 3.6), MAT["slate"], Vector3(18, 0, 0))
	box(root, Vector3(0, 9.45, 0.12), Vector3(12.4, 0.28, 0.5), MAT["stone"])
	# neighbor buildings (street depth)
	for nb in [[-10.5, MAT["plaster_blue"], 8.5], [10.5, MAT["plaster_cream"], 9.5], [-17.5, MAT["stone"], 7.5], [17.5, MAT["plaster_ochre"], 8.0]]:
		var bx: float = nb[0]
		var bh: float = nb[2]
		box(root, Vector3(bx, bh / 2, -1.2), Vector3(8, bh, 2.4), nb[1])
		box(root, Vector3(bx, bh + 0.5, -1.4), Vector3(8.5, 0.2, 3.2), MAT["slate"], Vector3(20, 0, 0))
		for fl in range(3):
			for i in range(3):
				var wx := bx - 2.4 + i * 2.4
				var wy := 1.9 + fl * 2.6
				if wy < bh - 0.8:
					var lit := hashf(int(bx * 3), fl * 3 + i) > 0.55
					box(root, Vector3(wx, wy, 0.03), Vector3(1.0, 1.6, 0.08),
						emissive(Color(1.0, 0.72, 0.40), 0.85) if lit else std(Color(0.15, 0.21, 0.29), 0.15, 0.4))
					for sx in [-1.0, 1.0]:
						box(root, Vector3(wx + sx * 0.74, wy, 0.02), Vector3(0.4, 1.6, 0.05), MAT["green_enamel"])

	# ================= INTERIOR SHELL =================
	box(root, Vector3(0, -0.06, -4.75), Vector3(12, 0.12, 9.5), MAT["floor_wood"])          # wood floor y=0
	box(root, Vector3(0, 3.78, -4.75), Vector3(12, 0.16, 9.5), MAT["cream_wall"])           # ceiling
	for bx in [-4.0, -1.35, 1.35, 4.0]: # ceiling beams
		box(root, Vector3(bx, 3.58, -4.75), Vector3(0.24, 0.26, 9.5), MAT["dark_wood"])
	box(root, Vector3(0, 1.85, -9.55), Vector3(12, 3.7, 0.3), MAT["sage_wall"])             # back wall
	box(root, Vector3(-6.05, 1.85, -4.75), Vector3(0.3, 3.7, 9.5), MAT["cream_wall"])       # left wall
	box(root, Vector3(6.05, 1.85, -4.75), Vector3(0.3, 3.7, 9.5), MAT["cream_wall"])        # right wall
	# wainscot + trim
	box(root, Vector3(0, 0.55, -9.36), Vector3(12, 1.1, 0.08), MAT["green_wood"])
	box(root, Vector3(-5.86, 0.55, -4.75), Vector3(0.08, 1.1, 9.5), MAT["green_wood"])
	box(root, Vector3(5.86, 0.55, -4.75), Vector3(0.08, 1.1, 9.5), MAT["green_wood"])
	# checker rug runner from door
	for i in range(7):
		for j in range(2):
			box(root, Vector3(1.25 + j * 0.7, 0.008, -0.7 - i * 0.7), Vector3(0.68, 0.016, 0.68),
				std(Color(0.62, 0.20, 0.18) if (i + j) % 2 == 0 else Color(0.88, 0.80, 0.66), 0.98), Vector3.ZERO, false)

	# ---- counter along back wall with pastry case ----
	var ctr := Node3D.new()
	ctr.position = Vector3(-2.6, 0, -8.35)
	root.add_child(ctr)
	box(ctr, Vector3(0, 0.52, 0), Vector3(5.6, 1.04, 0.95), MAT["counter_wood"])
	for i in range(6):
		box(ctr, Vector3(-2.3 + i * 0.92, 0.52, 0.49), Vector3(0.68, 0.78, 0.04), MAT["green_wood"])
	box(ctr, Vector3(0, 1.08, 0), Vector3(5.85, 0.09, 1.12), std(Color(0.94, 0.91, 0.86), 0.28)) # marble top
	# glass pastry case with colorful rows
	box(ctr, Vector3(-1.35, 1.12, 0), Vector3(2.9, 0.06, 0.85), MAT["brass"])
	for lvl in range(2):
		var py := 1.22 + lvl * 0.34
		box(ctr, Vector3(-1.35, py - 0.04, 0), Vector3(2.8, 0.03, 0.78), std(Color(0.95, 0.93, 0.90), 0.3))
		for i in range(5):
			pastry(ctr, Vector3(-2.45 + i * 0.55, py, -0.16 + (i % 2) * 0.32), i + lvl * 2)
	var case_glass := box(ctr, Vector3(-1.35, 1.48, 0.44), Vector3(2.9, 0.72, 0.03), MAT["glass"], Vector3.ZERO, false)
	case_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box(ctr, Vector3(-1.35, 1.86, 0), Vector3(2.9, 0.05, 0.9), MAT["brass"])
	for sx in [-1.0, 1.0]:
		box(ctr, Vector3(-1.35 + sx * 1.45, 1.48, 0), Vector3(0.05, 0.72, 0.9), MAT["brass"])
	# espresso machine: brass boiler, pipes, cups on top, steam wand puff
	box(ctr, Vector3(1.85, 1.42, -0.12), Vector3(1.35, 0.62, 0.72), std(Color(0.72, 0.30, 0.22), 0.32, 0.55))
	cyl(ctr, Vector3(1.85, 1.86, -0.12), 0.30, 0.26, MAT["brass"], Vector3.ZERO, 20)
	for i in range(4):
		cup(ctr, Vector3(1.38 + i * 0.30, 1.80, 0.18), Color(0.95, 0.92, 0.88), i == 1)
	for sx in [-0.32, 0.32]:
		cyl(ctr, Vector3(1.85 + sx, 1.28, 0.30), 0.055, 0.16, MAT["brass"], Vector3.ZERO, 10)
		cup(ctr, Vector3(1.85 + sx, 1.12, 0.32), Color(0.85, 0.25, 0.22), true)
	# cake stand + jar of biscotti
	cyl(ctr, Vector3(0.55, 1.22, 0.18), 0.05, 0.20, MAT["brass"], Vector3.ZERO, 10)
	cyl(ctr, Vector3(0.55, 1.34, 0.18), 0.30, 0.035, std(Color(0.95, 0.93, 0.90), 0.3), Vector3.ZERO, 22)
	pastry(ctr, Vector3(0.45, 1.36, 0.10), 0)
	pastry(ctr, Vector3(0.68, 1.36, 0.28), 2)
	cyl(ctr, Vector3(2.85, 1.32, 0.15), 0.16, 0.42, MAT["glass"], Vector3.ZERO, 16).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in range(5):
		box(ctr, Vector3(2.85 + (hashf(i, 3) - 0.5) * 0.14, 1.34, 0.15 + (hashf(i, 5) - 0.5) * 0.14),
			Vector3(0.05, 0.44, 0.09), std(Color(0.82, 0.62, 0.38), 0.9), Vector3(hashf(i, 7) * 16 - 8, 0, hashf(i, 9) * 16 - 8))
	# back shelves: jars, bottles, cups, plants
	for lvl in range(3):
		var sy := 1.85 + lvl * 0.58
		box(root, Vector3(-2.6, sy, -9.18), Vector3(5.8, 0.06, 0.34), MAT["dark_wood"])
		for i in range(9):
			var jx := -5.15 + i * 0.64 + hashf(lvl, i) * 0.14
			var kind := (i + lvl) % 3
			if kind == 0:
				cyl(root, Vector3(jx, sy + 0.20, -9.18), 0.13, 0.34,
					std([Color(0.85, 0.62, 0.30), Color(0.55, 0.35, 0.20), Color(0.92, 0.85, 0.70)][(i + lvl) % 3], 0.5), Vector3.ZERO, 12)
				cyl(root, Vector3(jx, sy + 0.40, -9.18), 0.14, 0.06, MAT["dark_wood"], Vector3.ZERO, 12)
			elif kind == 1:
				cyl(root, Vector3(jx, sy + 0.24, -9.18), 0.085, 0.42,
					std([Color(0.16, 0.38, 0.30), Color(0.45, 0.16, 0.18), Color(0.20, 0.30, 0.48)][(i + lvl) % 3], 0.22, 0.2), Vector3.ZERO, 12, 0.035)
			else:
				cup(root, Vector3(jx, sy + 0.03, -9.14), [Color(0.85, 0.25, 0.22), Color(0.15, 0.45, 0.50), Color(0.95, 0.80, 0.35)][(i + lvl) % 3], false)
	# chalk menu board with chalk art (back wall right)
	box(root, Vector3(3.4, 2.25, -9.34), Vector3(3.4, 1.9, 0.09), MAT["dark_wood"])
	box(root, Vector3(3.4, 2.25, -9.28), Vector3(3.15, 1.65, 0.04), std(Color(0.14, 0.20, 0.18), 0.95))
	label(root, "~ MENU ~", Vector3(3.4, 2.82, -9.22), 74, Color(0.96, 0.94, 0.88))
	label(root, "espresso .... 3", Vector3(2.75, 2.42, -9.22), 46, Color(0.92, 0.90, 0.84))
	label(root, "croissant ... 4", Vector3(2.75, 2.08, -9.22), 46, Color(0.92, 0.90, 0.84))
	label(root, "tarte citron  5", Vector3(2.75, 1.74, -9.22), 46, Color(0.98, 0.88, 0.60))
	# chalk cup drawing: cup + steam swirls as thin boxes
	box(root, Vector3(4.55, 1.95, -9.22), Vector3(0.42, 0.30, 0.02), alpha_mat(Color(0.95, 0.94, 0.90, 0.85)), Vector3.ZERO, false)
	box(root, Vector3(4.55, 1.74, -9.22), Vector3(0.56, 0.04, 0.02), alpha_mat(Color(0.95, 0.94, 0.90, 0.85)), Vector3.ZERO, false)
	for i in range(3):
		box(root, Vector3(4.42 + i * 0.13, 2.28 + (i % 2) * 0.07, -9.22), Vector3(0.035, 0.30, 0.02),
			alpha_mat(Color(0.95, 0.94, 0.90, 0.75)), Vector3(0, 0, -14 + i * 14), false)
	# wall pictures (left wall) + round mirror (right wall)
	for i in range(3):
		var pz := -2.2 - i * 2.3
		box(root, Vector3(-5.86, 2.25, pz), Vector3(0.07, 1.15, 0.92), MAT["dark_wood"])
		box(root, Vector3(-5.81, 2.25, pz), Vector3(0.04, 0.98, 0.76),
			std([Color(0.72, 0.55, 0.38), Color(0.45, 0.58, 0.62), Color(0.80, 0.62, 0.45)][i], 0.85))
		sph(root, Vector3(-5.78, 2.42, pz), Vector3(0.05, 0.34, 0.34), emissive(Color(0.98, 0.80, 0.48), 0.35))
		box(root, Vector3(-5.78, 2.02, pz), Vector3(0.04, 0.30, 0.62), std(Color(0.30, 0.42, 0.34), 0.9), Vector3.ZERO, false)
	torus(root, Vector3(5.84, 2.35, -4.6), 0.62, 0.72, MAT["brass"], Vector3(0, 90, 0))
	cyl(root, Vector3(5.86, 2.35, -4.6), 0.62, 0.03, std(Color(0.82, 0.88, 0.90), 0.05, 0.9), Vector3(0, 0, 90), 28)
	# interior tables + chairs (camera threads between them)
	var table_spots := [[-3.6, -2.6], [-3.9, -5.6], [3.9, -2.8], [4.1, -5.9], [0.2, -7.0]]
	for ti in range(table_spots.size()):
		var tp: Array = table_spots[ti]
		cafe_table(root, Vector3(tp[0], 0, tp[1]), ti + 1)
		chair(root, Vector3(tp[0] - 0.85, 0, tp[1] + 0.15), 96 + ti * 14)
		chair(root, Vector3(tp[0] + 0.82, 0, tp[1] - 0.22), -84 + ti * 11)
		chair(root, Vector3(tp[0] + 0.10, 0, tp[1] + 0.88), 178 + ti * 9)
	# mother table foreground-left inside (hero table, extra pastries)
	cafe_table(root, Vector3(-1.55, 0, -4.35), 7)
	pastry(root, Vector3(-1.35, 0.775, -4.55), 3)
	chair(root, Vector3(-2.45, 0, -4.2), 92)
	chair(root, Vector3(-0.68, 0, -4.55), -96)
	# pendants + hanging plants + string lights inside
	pendant(root, Vector3(-3.4, 2.72, -3.2))
	pendant(root, Vector3(0.4, 2.72, -4.9))
	pendant(root, Vector3(3.9, 2.72, -3.4))
	pendant(root, Vector3(-2.4, 2.72, -7.3))
	pendant(root, Vector3(2.8, 2.72, -7.6), false)
	hanging_plant(root, Vector3(-5.1, 2.85, -1.4), 11)
	hanging_plant(root, Vector3(5.15, 2.85, -1.6), 23)
	hanging_plant(root, Vector3(-5.15, 2.85, -7.8), 37)
	hanging_plant(root, Vector3(5.1, 2.85, -8.0), 51)
	string_lights(root, Vector3(-5.7, 3.25, -2.0), Vector3(5.7, 3.25, -2.0), 0.42, 11, 3)
	string_lights(root, Vector3(-5.7, 3.25, -6.4), Vector3(5.7, 3.25, -6.4), 0.42, 11, 8)
	# floor plants corners + coat stand with hat
	planter(root, Vector3(-5.35, 0, -0.85), 1.25, 61)
	planter(root, Vector3(5.4, 0, -8.75), 1.15, 67)
	cyl(root, Vector3(5.35, 0.95, -0.9), 0.04, 1.9, MAT["dark_wood"], Vector3.ZERO, 10)
	cyl(root, Vector3(5.35, 0.04, -0.9), 0.30, 0.07, MAT["dark_wood"], Vector3.ZERO, 14)
	for i in range(4):
		var a := i * PI / 2.0 + 0.4
		beam(root, Vector3(5.35, 1.72, -0.9), Vector3(5.35 + cos(a) * 0.30, 1.86, -0.9 + sin(a) * 0.30), 0.022, MAT["dark_wood"], 6)
	cyl(root, Vector3(5.62, 1.86, -0.78), 0.21, 0.035, std(Color(0.30, 0.22, 0.16), 0.9), Vector3(10, 0, 8), 18)
	cyl(root, Vector3(5.62, 1.95, -0.78), 0.12, 0.15, std(Color(0.30, 0.22, 0.16), 0.9), Vector3(10, 0, 8), 16)
	# sleeping cat on interior windowsill of window A (sun patch)
	cat(root, Vector3(-4.55, 0.60, -0.28), -18)
	# light shafts: translucent golden slabs from windows slanting to floor
	var shaft_m := alpha_mat(Color(1.0, 0.76, 0.44, 0.10))
	for sh in [[-3.4, 3.6], [-0.1, 1.3], [4.1, 2.6]]:
		var slab := box(root, Vector3(sh[0] + 0.55, 1.55, -1.75), Vector3(sh[1], 0.03, 4.6), shaft_m, Vector3(-33, 0, 0), false)
		slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var slab2 := box(root, Vector3(sh[0] + 0.35, 1.85, -1.45), Vector3(sh[1] * 0.55, 0.03, 3.9),
			alpha_mat(Color(1.0, 0.82, 0.52, 0.08)), Vector3(-33, 0, 0), false)
		slab2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# dust motes drifting in shafts
	for i in range(46):
		var wx: float = [-3.4, -0.1, 4.1][i % 3] + (hashf(i, 13) - 0.5) * 2.4
		var mp := Vector3(wx + hashf(i, 17) * 0.9, 0.35 + hashf(i, 19) * 2.3, -0.4 - hashf(i, 23) * 3.4)
		var mote := sph(root, mp, Vector3.ONE * (0.016 + hashf(i, 29) * 0.022),
			alpha_mat(Color(1.0, 0.86, 0.60, 0.55)), Vector3.ZERO)
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		motes.append([mote, mp, hashf(i, 31) * TAU])

	# ================= OUTDOOR LIFE =================
	# real CC0 models: table sets, planters, lamps
	model(root, "res://assets/models/outdoor_table_chair_set_01/outdoor_table_chair_set_01_1k.gltf", Vector3(-4.3, 0, 2.15), 55)
	model(root, "res://assets/models/outdoor_table_chair_set_01/outdoor_table_chair_set_01_1k.gltf", Vector3(4.55, 0, 2.3), 125)
	model(root, "res://assets/models/planter_box_01/planter_box_01_1k.gltf", Vector3(-1.55, 0, 1.15), 4)
	model(root, "res://assets/models/planter_box_01/planter_box_01_1k.gltf", Vector3(2.95, 0, 1.05), -6)
	foliage(root, Vector3(-1.55, 0.72, 1.15), 0.8, 71)
	foliage(root, Vector3(2.95, 0.72, 1.05), 0.8, 83)
	model(root, "res://assets/models/street_lamp_01/street_lamp_01_1k.gltf", Vector3(-6.9, 0, 3.6), 30)
	model(root, "res://assets/models/street_lamp_01/street_lamp_01_1k.gltf", Vector3(7.1, 0, 3.4), -30)
	planter(root, Vector3(-5.85, 0, 0.85), 1.05, 91)
	planter(root, Vector3(5.9, 0, 0.8), 1.05, 97)
	# A-frame chalk menu on sidewalk
	var af := Node3D.new()
	af.position = Vector3(0.15, 0, 2.75)
	af.rotation_degrees.y = 14
	root.add_child(af)
	for sgn in [-1.0, 1.0]:
		box(af, Vector3(0, 0.52, sgn * 0.20), Vector3(0.72, 1.05, 0.05), MAT["dark_wood"], Vector3(sgn * 16, 0, 0))
		box(af, Vector3(0, 0.52, sgn * 0.235), Vector3(0.58, 0.88, 0.03), std(Color(0.14, 0.20, 0.18), 0.95), Vector3(sgn * 16, 0, 0))
	label(af, "MENU", Vector3(0, 0.80, 0.30), 56, Color(0.96, 0.94, 0.88), Vector3(16, 0, 0))
	label(af, "cafe  croissant", Vector3(0, 0.52, 0.335), 34, Color(0.92, 0.90, 0.84), Vector3(16, 0, 0))
	label(af, "tarte du jour", Vector3(0, 0.32, 0.37), 34, Color(0.98, 0.88, 0.60), Vector3(16, 0, 0))
	# bicycle leaning by window C, pigeons pecking, string lights over sidewalk
	bicycle(root, Vector3(5.15, 0, 0.62), -8)
	pigeon(root, Vector3(-2.75, 0, 3.35), 40, 5)
	pigeon(root, Vector3(-2.25, 0, 3.85), -70, 9)
	pigeon(root, Vector3(3.55, 0, 4.15), 130, 13)
	pigeon(root, Vector3(-5.6, 0, 2.6), 15, 17)
	string_lights(root, Vector3(-6.6, 4.35, 3.3), Vector3(0.2, 3.95, 0.35), 0.5, 9, 21)
	string_lights(root, Vector3(0.2, 3.95, 0.35), Vector3(6.8, 4.35, 3.2), 0.5, 9, 27)
	# crates + sacks by side door, barrels
	box(root, Vector3(-6.55, 0.32, 0.9), Vector3(0.64, 0.64, 0.64), MAT["floor_wood"], Vector3(0, 12, 0))
	box(root, Vector3(-6.5, 0.94, 0.85), Vector3(0.54, 0.54, 0.54), MAT["chair_wood"], Vector3(0, -8, 0))
	cyl(root, Vector3(6.6, 0.44, 1.15), 0.32, 0.88, MAT["floor_wood"], Vector3.ZERO, 16, 0.29)
	torus(root, Vector3(6.6, 0.44, 1.15), 0.31, 0.355, MAT["iron"])

	# ---- characters grounded (feet y=0) ----
	character(root, "res://assets/c01_millar_stand.png", Vector3(3.35, 0, 3.55), 1.78, 602.0 / 619.0, 14, 0.0)   # outside
	character(root, "res://assets/c02_mother_proud.png", Vector3(-2.55, 0, -4.35), 1.66, 596.0 / 613.0, 58, 1.9) # inside at her table

	cam = Camera3D.new()
	cam.fov = 58
	cam.far = 140
	add_child(cam)
	cam.current = true
	if still_at >= 0.0:
		t = still_times[0] if still_at > 90.0 else still_at
	frame_idx = from_frame
	if still_at < 0.0:
		t = float(from_frame) / 30.0
	_update(t)
	print("BUILD_MS=", Time.get_ticks_msec() - start_ms, " nodes=", get_tree().get_node_count())

# camera keys: [time, position, look] continuous dolly, beats every ~1.5s
const KEYS := [
	[0.0, Vector3(-3.9, 2.35, 13.2), Vector3(0.4, 2.5, 0.0)],
	[1.5, Vector3(-1.9, 2.0, 9.3), Vector3(0.9, 2.0, 0.0)],
	[3.0, Vector3(0.35, 1.78, 5.9), Vector3(1.55, 1.55, -0.6)],
	[4.3, Vector3(1.55, 1.68, 2.9), Vector3(1.15, 1.40, -4.2)],
	[5.4, Vector3(1.60, 1.66, -0.35), Vector3(0.1, 1.30, -5.2)],
	[6.7, Vector3(0.95, 1.72, -2.85), Vector3(-1.9, 1.12, -4.9)],
	[8.1, Vector3(-0.35, 1.62, -3.55), Vector3(-2.25, 1.05, -4.75)],
	[9.0, Vector3(-1.15, 1.85, -5.6), Vector3(-0.4, 1.45, -3.2)],
	[10.0, Vector3(-2.7, 2.25, -7.6), Vector3(1.7, 1.55, 2.6)],
]

func _update(time: float) -> void:
	var k0: Array = KEYS[0]
	var k1: Array = KEYS[KEYS.size() - 1]
	for i in range(KEYS.size() - 1):
		if time >= KEYS[i][0] and time <= KEYS[i + 1][0]:
			k0 = KEYS[i]
			k1 = KEYS[i + 1]
			break
	var span: float = maxf(k1[0] - k0[0], 0.001)
	var lp := clampf((time - k0[0]) / span, 0.0, 1.0)
	var e := lp * lp * (3.0 - 2.0 * lp)
	cam.position = (k0[1] as Vector3).lerp(k1[1], e)
	cam.look_at((k0[2] as Vector3).lerp(k1[2], e), Vector3.UP)
	# characters breathing, feet planted
	for cd in chars:
		var s: Sprite3D = cd[0]
		var br := 1.0 + sin(time * 1.7 + cd[2]) * 0.008
		s.scale = Vector3(2.0 - br, br, 1.0)
		s.position.y = cd[1] * br
	# steam curls rising + fading
	for sd in steam:
		var sp: MeshInstance3D = sd[0]
		var base: Vector3 = sd[1]
		var ph: float = sd[2]
		var cyc := fmod(time * 0.42 + ph, 1.0)
		sp.position = base + Vector3(sin(time * 2.2 + ph * 5.0 + cyc * 6.0) * 0.028, cyc * 0.34, cos(time * 1.9 + ph * 4.0) * 0.018)
		var sc := 0.55 + cyc * 1.15
		sp.scale = Vector3(0.05, 0.09, 0.05) * sc
		sp.transparency = cyc * 0.85
	# dust motes drift
	for md in motes:
		var m: MeshInstance3D = md[0]
		var base: Vector3 = md[1]
		var ph: float = md[2]
		m.position = base + Vector3(sin(time * 0.35 + ph) * 0.14, sin(time * 0.22 + ph * 2.0) * 0.10, cos(time * 0.28 + ph) * 0.12)
	# pigeons peck + shuffle
	for pd in pigeons:
		var g: Node3D = pd[0]
		var base: Vector3 = pd[1]
		var ph: float = pd[3]
		var peck := maxf(sin(time * 2.6 + ph * 3.0), 0.0)
		g.rotation_degrees.x = peck * peck * 26.0
		g.position = base + Vector3(sin(time * 0.30 + ph) * 0.22, 0, cos(time * 0.24 + ph * 1.6) * 0.18)
		g.rotation_degrees.y = pd[2] + sin(time * 0.4 + ph) * 34.0
	# cat breathes, tail tip flicks
	if cat_body:
		var cb := 1.0 + sin(time * 1.15) * 0.022
		cat_body.scale = Vector3(1.0, cb, 1.0)
	if cat_tail:
		cat_tail.rotation.y = sin(time * 0.9) * 0.16 + maxf(sin(time * 0.45 + 2.0), 0.0) * sin(time * 6.0) * 0.10
	# hanging plants sway gently, bulbs warm-flicker
	for hd in hang_plants:
		(hd[0] as Node3D).rotation.z = sin(time * 0.7 + hd[1]) * 0.028
		(hd[0] as Node3D).rotation.x = cos(time * 0.55 + hd[1]) * 0.022

func _process(delta: float) -> void:
	frames += 1
	if still_at >= 0.0:
		var cur: float = still_times[still_idx] if still_at > 90.0 else still_at
		_update(cur)
		if frames >= 6:
			var img := get_viewport().get_texture().get_image()
			var out := still_out % still_idx if still_at > 90.0 else still_out
			img.save_png(out)
			print("STILL_SAVED ", out, " ", img.get_size())
			still_idx += 1
			frames = 0
			if still_at <= 90.0 or still_idx >= still_times.size():
				get_tree().quit()
		return
	t = float(frame_idx) / 30.0
	_update(t)
	frame_idx += 1
	if frame_idx >= to_frame:
		get_tree().quit()
