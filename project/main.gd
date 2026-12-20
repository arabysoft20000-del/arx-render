extends Node3D
# PalmerSinai v3 — targeted fixes only on v2 (judges 3.7-3.9):
# graphics land on word (Remotion), camel/13s/30-33s/ending restaged,
# guide+companion walk sprites, tent walls/awnings, lighter rocks, dusk grade.
# ONE connected Godot 3D Sinai world + drawn 2.5D characters.
# Jagged noise-displaced flat-shaded rocks, alpha-frond palms w/ ringed trunks,
# VISIBLE Suez canal + felucca, dense Bedouin camp, rippled dunes, dust,
# golden-hour light, contact shadows, grounded actors, no clipping.
# WORD-EVENT sync: events fire at WhisperX word starts (see _update).
# CAMERA (toon engine): never still — hermite keys 1.5-3s + constant sway/bob
# + dolly push framing; flowing travel between zones, no hard cuts.
var cam: Camera3D
var sun: DirectionalLight3D
var t := 0.0
var frames := 0
var still_at := -1.0
var still_out := ""
var still_idx := 0
var still_times := [0.9, 2.9, 5.7, 6.9, 8.2, 10.8, 12.8, 15.9, 19.8, 21.0, 23.6, 26.2, 28.4, 29.3, 32.6, 35.2, 38.9, 42.6]
var still_list: Array = []
var range_from := -1
var range_to := -1
var range_frame := 0
var env_ref: Environment
var sky_mat: ProceduralSkyMaterial
const DUR := 43.9
var MAT := {}
var _cache := {}
var actors := {}
var tex := {}
var gtex := {}
var meta := {}
var motes: Array = []
var birds: Array = []
var smoke: Array = []
var embers: Array = []
var puffs: Array = []
var sparkles: Array = []
var dust_sheets: Array = []
var clouds: Array = []
var palms: Array = []
var pop_props: Array = []
var flag_mats: Array = []
var hang_lanterns: Array = []
var boat: Node3D
var boat2: Node3D
var steamer: Node3D
var water_mat: ShaderMaterial
var fire_light: OmniLight3D
var flash_light: OmniLight3D
var rock_meshes: Array = []
var frond_mesh: ArrayMesh
var tuft_mesh: ArrayMesh
var flag_a: Node3D
var flag_boat: Node3D
var flag_e: Node3D
var banner: Node3D
var tumbleweed: MeshInstance3D
var dissolve_quad: MeshInstance3D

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

func pbr(id: String, uv := Vector2.ONE, tint := Color.WHITE, tri := false) -> StandardMaterial3D:
	var base := "res://assets/pbr/" + id
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(base + "_diff_2k.jpg")
	m.albedo_color = tint
	m.set("texture_repeat", 1)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.uv1_scale = Vector3(uv.x, uv.y, 1.0)
	m.normal_enabled = true
	m.normal_texture = load(base + "_nor_gl_2k.jpg")
	m.normal_scale = 1.15
	m.roughness = 0.96
	return m

func gen_tex(name: String) -> Texture2D:
	if gtex.has(name):
		return gtex[name]
	var img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/gen/" + name + ".png"))
	img.generate_mipmaps()
	var tx := ImageTexture.create_from_image(img)
	gtex[name] = tx
	return tx

func tex_mat(name: String, uv := Vector2.ONE, tint := Color.WHITE, alpha_scissor := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = gen_tex(name)
	m.albedo_color = tint
	m.roughness = 0.95
	m.set("texture_repeat", 1)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.uv1_scale = Vector3(uv.x, uv.y, 1.0)
	if alpha_scissor:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.42
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func emissive(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.roughness = 0.4
	return m

func alpha_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func box(parent: Node3D, pos: Vector3, size: Vector3, m: Material, rot := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	b.material = m
	mi.mesh = b
	if maxf(size.x, maxf(size.y, size.z)) < 0.75:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.rotation_degrees = rot
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func cyl(parent: Node3D, pos: Vector3, r: float, h: float, m: Material, rot := Vector3.ZERO, seg := 14, r_top := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = r if r_top < 0.0 else r_top
	cy.bottom_radius = r
	cy.height = h
	cy.radial_segments = seg
	cy.material = m
	mi.mesh = cy
	if r < 0.13:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

func sph(parent: Node3D, pos: Vector3, dia: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 16
	s.rings = 11
	s.material = m
	mi.mesh = s
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = dia
	mi.rotation_degrees = rot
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

# ---------- jagged rocks: noise-displaced sphere grid, flat shaded ----------
func make_rock_mesh(seed: int) -> ArrayMesh:
	var lon := 16
	var lat := 12
	var pts: Array = []
	for j in range(lat + 1):
		var row: Array = []
		var phi := PI * float(j) / float(lat)
		for i in range(lon):
			var th := TAU * float(i) / float(lon)
			var dir := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			var n := 1.0 + 0.26 * sin(th * 3.0 + seed * 1.7) * sin(phi * 4.0 + seed) \
				+ 0.22 * sin(th * 7.0 - phi * 5.0 + seed * 2.3) \
				+ (hashf(seed * 31 + i, j * 7) - 0.5) * 0.30
			var p := dir * 0.5 * n
			p.y *= 0.82
			if p.y < -0.30:
				p.y = -0.30 - (p.y + 0.30) * 0.25
			row.append(p)
		pts.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(lat):
		for i in range(lon):
			var i2 := (i + 1) % lon
			var quad := [pts[j][i], pts[j][i2], pts[j + 1][i2], pts[j + 1][i]]
			for tri in [[0, 1, 2], [0, 2, 3]]:
				var a: Vector3 = quad[tri[0]]
				var b: Vector3 = quad[tri[1]]
				var c: Vector3 = quad[tri[2]]
				var nrm := (b - a).cross(c - a)
				if nrm.length() < 0.00001:
					continue
				nrm = nrm.normalized()
				if nrm.dot((a + b + c) / 3.0) < 0.0:
					nrm = -nrm
					var tmp := b
					b = c
					c = tmp
				for v in [a, b, c]:
					st.set_normal(nrm)
					st.set_uv(Vector2(v.x + v.z, v.y) * 1.4)
					st.add_vertex(v)
	return st.commit()

func rock(parent: Node3D, pos: Vector3, dia: Vector3, seed: int, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = rock_meshes[seed % rock_meshes.size()]
	mi.material_override = mat if mat else MAT["rock"]
	mi.position = pos
	mi.scale = dia
	mi.rotation_degrees = Vector3(hashf(seed, 1) * 16 - 8, hashf(seed, 2) * 360, hashf(seed, 3) * 16 - 8)
	parent.add_child(mi)
	return mi

# ---------- palm frond: curved alpha strip ----------
func make_frond_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 7
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	for i in range(segs + 1):
		var f := float(i) / float(segs)
		var cx := f * 3.15
		var cy := sin(f * PI * 0.62) * 0.85 - f * f * 1.55
		var w := 0.70 * sin(PI * clampf(f * 1.15, 0.03, 1.0)) + 0.02
		var l := Vector3(cx, cy, -w)
		var r := Vector3(cx, cy, w)
		if i > 0:
			var pf := float(i - 1) / float(segs)
			var quad := [prev_l, prev_r, r, l]
			var uvs := [Vector2(pf, 0), Vector2(pf, 1), Vector2(f, 1), Vector2(f, 0)]
			for tri in [[0, 1, 2], [0, 2, 3]]:
				for k in tri:
					st.set_normal(Vector3.UP)
					st.set_uv(uvs[k])
					st.add_vertex(quad[k])
		prev_l = l
		prev_r = r
	return st.commit()

func make_tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(3):
		var ang := PI * float(k) / 3.0
		var d := Vector3(cos(ang), 0, sin(ang)) * 0.5
		var quad := [-d, d, d + Vector3(0, 1, 0), -d + Vector3(0, 1, 0)]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for tri in [[0, 1, 2], [0, 2, 3]]:
			for idx in tri:
				st.set_normal(Vector3.UP)
				st.set_uv(uvs[idx])
				st.add_vertex(quad[idx])
	return st.commit()

func palm(parent: Node3D, pos: Vector3, h: float, lean: float, seed: int) -> void:
	var g := Node3D.new()
	g.position = pos
	parent.add_child(g)
	palms.append([g, seed])
	var top := Vector3(lean * h * 0.32, h, 0)
	var prev := Vector3.ZERO
	for i in range(1, 5):
		var f := float(i) / 4.0
		var p := Vector3(lean * h * 0.32 * f * f, h * f, 0)
		beam(g, prev, p, 0.20 - 0.075 * f, MAT["trunk"], 9)
		prev = p
	cyl(g, Vector3(0, 0.14, 0), 0.34, 0.3, MAT["trunk"], Vector3.ZERO, 9, 0.24)
	for i in range(3):
		var ff := MeshInstance3D.new()
		ff.mesh = frond_mesh
		ff.material_override = MAT["frond_dry"]
		ff.position = Vector3(0, 0.06, 0)
		ff.rotation_degrees = Vector3(0, hashf(seed, i + 40) * 360, 4)
		ff.scale = Vector3.ONE * 0.8
		ff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(ff)
	for layer in range(2):
		var count := 7 if layer == 0 else 5
		for i in range(count):
			var ang := TAU * float(i) / float(count) + hashf(seed, i + layer * 20) * 0.5 + layer * 0.35
			var fr := MeshInstance3D.new()
			fr.mesh = frond_mesh
			fr.material_override = MAT["frond"] if (i + layer) % 2 == 0 else MAT["frond2"]
			fr.position = top + Vector3(0, 0.12 - layer * 0.22, 0)
			fr.rotation_degrees = Vector3(0, -rad_to_deg(ang), 16 - layer * 26 + hashf(seed, i + 60) * 10)
			var sc := (0.92 + hashf(seed, i + 70) * 0.3) * (1.0 if layer == 0 else 0.82)
			fr.scale = Vector3(sc, sc, sc)
			fr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.add_child(fr)
	sph(g, top + Vector3(0, 0.02, 0), Vector3(0.55, 0.5, 0.55), MAT["frond2"])
	for i in range(4):
		var a := i * 1.7 + seed
		var dc := sph(g, top + Vector3(cos(a) * 0.32, -0.52, sin(a) * 0.32), Vector3(0.30, 0.62, 0.30), MAT["dates"])
		dc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func dead_tree(parent: Node3D, pos: Vector3, h: float, seed: int) -> void:
	var g := Node3D.new()
	g.position = pos
	parent.add_child(g)
	var m: Material = MAT["pole"]
	beam(g, Vector3.ZERO, Vector3(0.25, h * 0.62, 0), 0.13, m, 7)
	beam(g, Vector3(0.25, h * 0.62, 0), Vector3(0.95, h, 0.25), 0.07, m, 6)
	beam(g, Vector3(0.25, h * 0.62, 0), Vector3(-0.65, h * 0.94, -0.2), 0.06, m, 6)
	beam(g, Vector3(0.6, h * 0.82, 0.12), Vector3(1.35, h * 0.98, -0.15), 0.035, m, 5)
	beam(g, Vector3(-0.2, h * 0.8, -0.1), Vector3(-1.0, h * 0.86, 0.3), 0.03, m, 5)

func tent(parent: Node3D, pos: Vector3, w: float, d: float, h: float, rot_y: float, fabric: String) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation_degrees.y = rot_y
	parent.add_child(g)
	var roof_h := h * 0.46
	var wall_h := 0.92
	var slope := sqrt(pow(w * 0.5, 2.0) + roof_h * roof_h)
	var ang := rad_to_deg(atan2(roof_h, w * 0.5))
	var fm: Material = tex_mat(fabric, Vector2(1.6, 1.2))
	for side in [-1.0, 1.0]:
		box(g, Vector3(side * w * 0.25, wall_h + roof_h * 0.5, 0), Vector3(slope, 0.05, d), fm, Vector3(0, 0, -side * ang))
		box(g, Vector3(side * w * 0.5, wall_h * 0.5, 0), Vector3(0.04, wall_h, d), fm)
	for gz in [-d * 0.5, d * 0.5]:
		var gst := SurfaceTool.new()
		gst.begin(Mesh.PRIMITIVE_TRIANGLES)
		gst.set_normal(Vector3(0, 0, signf(gz)))
		var vs := [Vector3(-w * 0.5, wall_h, gz), Vector3(w * 0.5, wall_h, gz), Vector3(0, wall_h + roof_h, gz)]
		var uvs := [Vector2(0, 0), Vector2(1.6, 0), Vector2(0.8, 1.1)]
		for i in range(3):
			gst.set_uv(uvs[i])
			gst.add_vertex(vs[i])
		var gm := MeshInstance3D.new()
		gm.mesh = gst.commit()
		var gmat := tex_mat(fabric, Vector2.ONE)
		gmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		gm.material_override = gmat
		g.add_child(gm)
	box(g, Vector3(0, wall_h * 0.5, -d * 0.5 - 0.015), Vector3(w * 0.72, wall_h, 0.03), fm)
	box(g, Vector3(0, 0.42, -d * 0.5 - 0.03), Vector3(w * 0.34, 0.84, 0.03), std(Color(0.07, 0.05, 0.04), 1.0))
	box(g, Vector3(0, wall_h * 0.5, d * 0.5 + 0.015), Vector3(w * 0.72, wall_h, 0.03), fm)
	cyl(g, Vector3(w * 0.24, 0.62, -d * 0.5 - 0.05), 0.07, 0.72, fm, Vector3(0, 0, 8), 8)
	# porch awnings + poles on both gable ends: reads as a tent, not a pyramid
	for gz2 in [-1.0, 1.0]:
		box(g, Vector3(0, 1.20, gz2 * (d * 0.5 + 0.42)), Vector3(w * 0.74, 0.045, 0.95), fm, Vector3(gz2 * 17.0, 0, 0))
		box(g, Vector3(0, 1.07, gz2 * (d * 0.5 + 0.86)), Vector3(w * 0.74, 0.20, 0.03), fm)
		for sx2 in [-1.0, 1.0]:
			beam(g, Vector3(sx2 * w * 0.34, 0, gz2 * (d * 0.5 + 0.82)), Vector3(sx2 * w * 0.34, 1.10, gz2 * (d * 0.5 + 0.82)), 0.035, MAT["pole"], 7)
	beam(g, Vector3(0, wall_h + roof_h + 0.07, -d * 0.58), Vector3(0, wall_h + roof_h + 0.07, d * 0.58), 0.035, MAT["pole"], 7)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var corner := Vector3(sx * w * 0.5, 0.14, sz * d * 0.5)
			beam(g, corner, corner + Vector3(sx * 0.95, -0.12, sz * 0.6), 0.014, MAT["rope"], 5)
			cyl(g, corner + Vector3(sx * 0.95, 0.09, sz * 0.6), 0.03, 0.3, MAT["pole"], Vector3(sx * 18, 0, 0), 6)
	sph(g, Vector3(0, wall_h + roof_h + 0.16, 0), Vector3(0.13, 0.13, 0.13), MAT["brass"])

func crate(parent: Node3D, pos: Vector3, s: float, rot_y: float) -> void:
	box(parent, pos + Vector3(0, s * 0.5, 0), Vector3(s, s, s), MAT["planks"], Vector3(0, rot_y, 0))
	box(parent, pos + Vector3(0, s * 0.5, 0), Vector3(s * 1.05, s * 0.15, s * 1.05), MAT["pole"], Vector3(0, rot_y, 0))
	box(parent, pos + Vector3(0, s * 0.97, 0), Vector3(s * 1.02, s * 0.08, s * 0.3), MAT["pole"], Vector3(0, rot_y, 0))

func barrel(parent: Node3D, pos: Vector3) -> void:
	cyl(parent, pos + Vector3(0, 0.42, 0), 0.30, 0.84, MAT["planks"], Vector3.ZERO, 16, 0.27)
	cyl(parent, pos + Vector3(0, 0.42, 0), 0.335, 0.07, MAT["iron"], Vector3.ZERO, 16)
	cyl(parent, pos + Vector3(0, 0.80, 0), 0.30, 0.05, MAT["iron"], Vector3.ZERO, 16)

func pot(parent: Node3D, pos: Vector3, s: float, c: Color) -> void:
	var m := std(c, 0.85)
	sph(parent, pos + Vector3(0, s * 0.42, 0), Vector3(s, s * 0.92, s), m)
	cyl(parent, pos + Vector3(0, s * 0.88, 0), s * 0.30, s * 0.30, m, Vector3.ZERO, 12, s * 0.36)
	cyl(parent, pos + Vector3(0, s * 1.02, 0), s * 0.38, s * 0.09, m, Vector3.ZERO, 12)

func sack_pile(parent: Node3D, pos: Vector3, seed: int) -> void:
	for i in range(4):
		var a := hashf(seed, i) * TAU
		var p := pos + Vector3(cos(a) * 0.34, 0.22, sin(a) * 0.3)
		if i == 3:
			p = pos + Vector3(0, 0.58, 0)
		sph(parent, p, Vector3(0.62, 0.48, 0.55), MAT["canvas_dark"], Vector3(0, hashf(seed, i + 9) * 90, 0))

func lantern_prop(parent: Node3D, pos: Vector3) -> void:
	cyl(parent, pos + Vector3(0, 0.05, 0), 0.09, 0.10, MAT["brass"], Vector3.ZERO, 10)
	sph(parent, pos + Vector3(0, 0.24, 0), Vector3(0.17, 0.26, 0.17), emissive(Color(1.0, 0.72, 0.34), 2.4))
	cyl(parent, pos + Vector3(0, 0.42, 0), 0.07, 0.10, MAT["brass"], Vector3.ZERO, 10, 0.045)

func hanging_lantern(parent: Node3D, pos: Vector3, phase: float) -> void:
	var g := Node3D.new()
	g.position = pos
	parent.add_child(g)
	beam(g, Vector3.ZERO, Vector3(0, -0.34, 0), 0.012, MAT["iron"], 5)
	lantern_prop(g, Vector3(0, -0.78, 0))
	hang_lanterns.append([g, phase])

func flag(parent: Node3D, pos: Vector3, h: float, texname: String, w := 1.25) -> Node3D:
	var g := Node3D.new()
	g.position = pos
	parent.add_child(g)
	cyl(g, Vector3(0, h * 0.5, 0), 0.035, h, MAT["pole"], Vector3.ZERO, 8)
	sph(g, Vector3(0, h + 0.05, 0), Vector3(0.11, 0.11, 0.11), MAT["brass"])
	var cloth := Node3D.new()
	cloth.position = Vector3(0.03, h - w * 0.34, 0)
	g.add_child(cloth)
	var pm := PlaneMesh.new()
	pm.size = Vector2(w, w * 0.62)
	pm.subdivide_width = 14
	pm.subdivide_depth = 6
	pm.orientation = PlaneMesh.FACE_Z
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.position = Vector3(w * 0.5, 0, 0)
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode cull_disabled;\nuniform sampler2D tex : source_color;\nuniform float t = 0.0;\nvoid vertex(){ float f = UV.x; VERTEX.z += sin(f*7.0 - t*6.5)*0.085*f; VERTEX.y += sin(f*5.0 - t*5.2)*0.03*f; }\nvoid fragment(){ ALBEDO = texture(tex, UV).rgb; ROUGHNESS = 0.9; }\n"
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("tex", gen_tex(texname))
	mi.material_override = sm
	flag_mats.append(sm)
	cloth.add_child(mi)
	g.set_meta("cloth", cloth)
	return g

func register_pop(node: Node3D, t0: float, mode := "pop") -> void:
	pop_props.append([node, t0, node.scale, node.position, mode])
	node.visible = false

func make_actor(parent: Node3D, key: String) -> void:
	var s := Sprite3D.new()
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.shaded = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.alpha_scissor_threshold = 0.5
	s.modulate = Color(0.90, 0.84, 0.74)
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	parent.add_child(s)
	var disc := cyl(parent, Vector3.ZERO, 0.44, 0.014, alpha_mat(Color(0.08, 0.05, 0.02, 0.50)), Vector3.ZERO, 26)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.scale = Vector3(1.3, 1, 0.72)
	actors[key] = {"s": s, "disc": disc, "cur": ""}

func place(key: String, pose: String, pos: Vector3, flip := false, bob := 0.0, pop := 1.0, vis := true, tilt := 0.0, darken := 1.0, hscale := 1.0) -> void:
	var a: Dictionary = actors[key]
	var s: Sprite3D = a["s"]
	var disc: MeshInstance3D = a["disc"]
	s.visible = vis
	disc.visible = vis
	if not vis:
		return
	if a["cur"] != pose:
		a["cur"] = pose
		s.texture = tex[pose]
	var m: Dictionary = meta[pose]
	var h: float = m["h"] * pop * hscale
	s.pixel_size = h / float(s.texture.get_height())
	var feet_frac: float = m["feet_frac"]
	s.position = Vector3(pos.x, pos.y + (feet_frac - 0.5) * h + bob, pos.z)
	s.flip_h = flip
	var blink := 0.982 if fmod(t * 0.31 + pos.x * 0.37, 1.0) < 0.018 else 1.0
	s.scale = Vector3(1.0, blink, 1.0)
	s.rotation_degrees.z = tilt + sin(t * 1.35 + pos.x * 1.7) * 0.55
	s.modulate = Color(0.90 * darken, 0.84 * darken, 0.74 * darken)
	disc.position = Vector3(pos.x + 0.16, maxf(pos.y, 0.0) + 0.012, pos.z + 0.07)
	var ds: float = clampf(h / 1.7, 0.35, 1.5)
	disc.scale = Vector3(1.3 * ds, 1, 0.72 * ds)

func pop_at(time: float, t0: float) -> float:
	var d := (time - t0) / 0.10
	return 1.0 + 0.05 * exp(-d * d)

func walk_pose(dist: float) -> String:
	var phase := int(floor(dist / 0.31)) % 4
	return ["bedouin_walk1", "bedouin_profile", "bedouin_walk2", "bedouin_profile"][phase]

func actor_walk_pose(prefix: String, dist: float) -> String:
	var phase := int(floor(maxf(dist, 0.0) / 0.31)) % 4
	return [prefix + "_walk1", prefix + "_walk2", prefix + "_walk3", prefix + "_walk2"][phase]

func ground_height(x: float, z: float) -> float:
	var corridor := smoothstep(7.0, 16.0, absf(z))
	var dunes := (sin(x * 0.16 + z * 0.22) * 0.5 + 0.5) * 3.2 + (sin(x * 0.05 - z * 0.11) * 0.5 + 0.5) * 3.6
	var h := dunes * corridor
	if z < -8.0:
		h += smoothstep(-8.0, -30.0, z) * 4.5
	var fd := Vector2(x - 47.0, z + 7.0).length()
	h += maxf(0.0, 2.1 - fd * 0.34)
	h += sin(x * 2.6 + z * 3.8 + sin(x * 0.4) * 2.0) * 0.028 * smoothstep(2.6, 6.0, absf(z))
	return h

func build_ground(parent: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 := -62.0
	var x1 := 66.0
	var z0 := -38.0
	var z1 := 36.0
	var nx := 168
	var nz := 96
	for iz in range(nz):
		for ix in range(nx):
			var xa := x0 + (x1 - x0) * ix / nx
			var xb := x0 + (x1 - x0) * (ix + 1) / nx
			var za := z0 + (z1 - z0) * iz / nz
			var zb := z0 + (z1 - z0) * (iz + 1) / nz
			var v := [Vector3(xa, ground_height(xa, za), za), Vector3(xb, ground_height(xb, za), za),
				Vector3(xb, ground_height(xb, zb), zb), Vector3(xa, ground_height(xa, zb), zb)]
			for idx in [0, 1, 2, 0, 2, 3]:
				var vv: Vector3 = v[idx]
				st.set_uv(Vector2(vv.x, vv.z) * 0.085)
				var tint := 0.92 + clampf(vv.y * 0.05, 0.0, 0.14) + hashf(ix, iz) * 0.05
				st.set_color(Color(tint, tint * 0.98, tint * 0.95))
				st.add_vertex(vv)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MAT["sand"]
	parent.add_child(mi)

func multimesh(parent: Node3D, mesh: Mesh, mat: Material, transforms: Array, colors: Array = []) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	if colors.size() > 0:
		mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
		if colors.size() > 0:
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

func _ready() -> void:
	var start_ms := Time.get_ticks_msec()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--still="):
			still_at = float(arg.trim_prefix("--still="))
		if arg.begins_with("--out="):
			still_out = arg.trim_prefix("--out=")
		if arg.begins_with("--stills="):
			for part in arg.trim_prefix("--stills=").split(","):
				still_list.append(float(part))
			still_at = 50.0
		if arg.begins_with("--from-frame="):
			range_from = int(arg.trim_prefix("--from-frame="))
		if arg.begins_with("--to-frame="):
			range_to = int(arg.trim_prefix("--to-frame="))
	range_frame = range_from
	meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/chars/meta.json"))
	for k in meta.keys():
		tex[k] = load("res://assets/chars/" + k + ".png")
	for i in range(8):
		rock_meshes.append(make_rock_mesh(i + 3))
	frond_mesh = make_frond_mesh()
	tuft_mesh = make_tuft_mesh()

	MAT["sand"] = pbr("aerial_sand", Vector2(0.5, 0.5), Color(0.76, 0.67, 0.57), true)
	MAT["sand"].normal_scale = 0.5
	MAT["sand"].vertex_color_use_as_albedo = true
	MAT["rock"] = pbr("rock_face_03", Vector2(1.5, 1.5), Color(1.12, 0.98, 0.84), true)
	MAT["rock_dark"] = pbr("rock_face_03", Vector2(1.5, 1.5), Color(1.02, 0.90, 0.78), true)
	MAT["rock_red"] = pbr("rock_face_03", Vector2(1.5, 1.5), Color(1.10, 0.86, 0.70), true)
	MAT["rock"].normal_scale = 0.52
	MAT["rock_dark"].normal_scale = 0.48
	MAT["rock_red"].normal_scale = 0.45
	MAT["sandstone"] = pbr("sandstone_blocks_08", Vector2(3, 1.4), Color(1.0, 0.9, 0.74))
	MAT["planks"] = pbr("weathered_brown_planks", Vector2(1.2, 1.2), Color(0.95, 0.8, 0.62))
	MAT["canvas"] = std(Color(0.88, 0.78, 0.62), 0.96)
	MAT["canvas_dark"] = std(Color(0.66, 0.54, 0.40), 0.96)
	MAT["trunk"] = tex_mat("trunk", Vector2(2, 3), Color(1.05, 0.98, 0.9))
	MAT["frond"] = tex_mat("frond", Vector2.ONE, Color(1.0, 1.05, 0.95), true)
	MAT["frond2"] = tex_mat("frond", Vector2.ONE, Color(0.78, 0.95, 0.72), true)
	MAT["frond_dry"] = tex_mat("frond", Vector2.ONE, Color(1.25, 0.95, 0.55), true)
	MAT["tuft"] = tex_mat("tuft", Vector2.ONE, Color(1.05, 1.0, 0.8), true)
	MAT["reed"] = tex_mat("tuft", Vector2.ONE, Color(0.55, 0.95, 0.55), true)
	MAT["dates"] = std(Color(0.88, 0.48, 0.14), 0.75)
	MAT["pole"] = std(Color(0.36, 0.25, 0.16), 0.95)
	MAT["rope"] = std(Color(0.74, 0.62, 0.44), 0.98)
	MAT["iron"] = std(Color(0.13, 0.13, 0.14), 0.5, 0.7)
	MAT["brass"] = std(Color(0.82, 0.60, 0.26), 0.32, 0.85)
	MAT["gold"] = std(Color(0.85, 0.58, 0.16), 0.45, 0.35)
	MAT["clay"] = std(Color(0.62, 0.36, 0.24), 0.88)
	MAT["clay2"] = std(Color(0.48, 0.32, 0.26), 0.88)

	# ---- golden-hour environment ----
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_m := ProceduralSkyMaterial.new()
	sky_m.sky_top_color = Color(0.10, 0.34, 0.68)
	sky_m.sky_horizon_color = Color(0.94, 0.68, 0.46)
	sky_m.ground_bottom_color = Color(0.35, 0.24, 0.16)
	sky_m.ground_horizon_color = Color(0.78, 0.44, 0.26)
	sky_m.sun_angle_max = 12.0
	sky_m.sun_curve = 0.12
	sky_m.sky_curve = 0.35
	sky_m.sky_energy_multiplier = 1.05
	sky_mat = sky_m
	sky.sky_material = sky_m
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.background_energy_multiplier = 0.92
	env_ref = env
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.58, 0.62, 0.78)
	env.ambient_light_energy = 0.72
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.fog_enabled = true
	env.fog_light_color = Color(0.82, 0.62, 0.46)
	env.fog_density = 0.0009
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.18
	env.adjustment_contrast = 1.08
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-31, -38, 0)
	sun.light_color = Color(1.0, 0.70, 0.42)
	sun.light_energy = 1.66
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.80
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 48.0
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-42, 125, 0)
	fill.light_color = Color(0.60, 0.70, 0.92)
	fill.light_energy = 0.65
	fill.shadow_enabled = false
	add_child(fill)
	var bounce := DirectionalLight3D.new()
	bounce.rotation_degrees = Vector3(-18, 168, 0)
	bounce.light_color = Color(1.0, 0.82, 0.62)
	bounce.light_energy = 0.42
	bounce.shadow_enabled = false
	add_child(bounce)
	flash_light = OmniLight3D.new()
	flash_light.position = Vector3(1.8, 2.6, 2.6)
	flash_light.light_color = Color(1.0, 0.25, 0.15)
	flash_light.light_energy = 0.0
	flash_light.omni_range = 12.0
	add_child(flash_light)

	var root := Node3D.new()
	add_child(root)
	build_ground(root)

	# distant jagged Sinai ridges (two layers)
	for i in range(10):
		var mx := -58.0 + i * 13.5 + hashf(i, 7) * 5.0
		var mh := 11.0 + hashf(i, 8) * 8.0
		rock(root, Vector3(mx, mh * 0.16, -44.0 - hashf(i, 9) * 7.0), Vector3(27, mh, 13), 700 + i, MAT["rock_red"])
	for i in range(8):
		var mx2 := -50.0 + i * 15.0 + hashf(i, 17) * 6.0
		var mh2 := 7.0 + hashf(i, 18) * 5.0
		rock(root, Vector3(mx2, mh2 * 0.14, -33.0 - hashf(i, 19) * 4.0), Vector3(20, mh2, 10), 730 + i)
	# scattered jagged boulders along corridor
	for i in range(64):
		var x := -52.0 + hashf(i, 21) * 112.0
		var z := (5.8 + hashf(i, 22) * 6.5) * (1.0 if i % 2 == 0 else -1.0)
		if x > 10.0 and x < 28.0:
			continue
		var s := 0.3 + hashf(i, 23) * 1.15
		rock(root, Vector3(x, s * 0.20, z), Vector3(s * 1.6, s * 1.05, s * 1.3), 100 + i)
	# pebbles + dry tufts (MultiMesh, cheap density)
	var peb: Array = []
	for i in range(300):
		var x := -54.0 + hashf(i, 41) * 116.0
		var z := (2.9 + hashf(i, 42) * 6.0) * (1.0 if i % 2 == 0 else -1.0)
		var s := 0.10 + hashf(i, 43) * 0.30
		var b := Basis(Vector3.UP, hashf(i, 44) * TAU).scaled(Vector3(s * 1.5, s, s * 1.2))
		peb.append(Transform3D(b, Vector3(x, s * 0.16, z)))
	multimesh(root, rock_meshes[1], MAT["rock"], peb)
	var tufts: Array = []
	var tuft_cols: Array = []
	for i in range(220):
		var x := -54.0 + hashf(i, 51) * 116.0
		var z := (3.1 + hashf(i, 52) * 6.5) * (1.0 if i % 3 != 0 else -1.0)
		var s := 0.24 + hashf(i, 53) * 0.34
		var b := Basis(Vector3.UP, hashf(i, 54) * TAU).scaled(Vector3(s, s * (0.8 + hashf(i, 55) * 0.6), s))
		tufts.append(Transform3D(b, Vector3(x, 0, z)))
		tuft_cols.append(Color(0.9 + hashf(i, 56) * 0.35, 0.95, 0.75))
	multimesh(root, tuft_mesh, MAT["tuft"], tufts, tuft_cols)

	# ===== ZONE A: open desert hook (x=-34) =====
	palm(root, Vector3(-38.6, 0, -5.6), 5.8, 0.5, 11)
	palm(root, Vector3(-29.4, 0, -7.6), 4.8, -0.4, 12)
	palm(root, Vector3(-40.5, 0, 2.8), 4.4, 0.65, 13)
	rock(root, Vector3(-31.0, 0.55, 3.6), Vector3(2.7, 1.8, 2.0), 201)
	rock(root, Vector3(-37.9, 0.4, 2.7), Vector3(1.9, 1.2, 1.5), 202)
	rock(root, Vector3(-35.2, 0.3, -3.4), Vector3(1.5, 0.95, 1.2), 203)
	dead_tree(root, Vector3(-28.6, 0, -4.8), 2.6, 5)
	crate(root, Vector3(-35.7, 0, -1.9), 0.62, 14)
	crate(root, Vector3(-35.7, 0.62, -1.9), 0.46, -9)
	barrel(root, Vector3(-34.85, 0, -2.35))
	sack_pile(root, Vector3(-36.4, 0, 1.7), 61)
	pot(root, Vector3(-31.5, 0, 0.9), 0.44, Color(0.55, 0.32, 0.21))
	# British flag — pops at بريطانيا 1.88s
	flag_a = flag(root, Vector3(-35.15, 0, -1.15), 3.1, "flag_uk", 1.35)
	register_pop(flag_a, 1.88, "rise")
	# professor's books + scroll — pop at أستاذ 2.62s
	var books := Node3D.new()
	books.position = Vector3(-33.35, 0, 0.72)
	books.scale = Vector3.ONE * 0.82
	root.add_child(books)
	box(books, Vector3(0, 0.07, 0), Vector3(0.52, 0.14, 0.38), std(Color(0.45, 0.16, 0.16), 0.8), Vector3(0, 12, 0))
	box(books, Vector3(0.02, 0.20, 0), Vector3(0.46, 0.12, 0.34), std(Color(0.16, 0.28, 0.45), 0.8), Vector3(0, -7, 0))
	box(books, Vector3(-0.01, 0.32, 0), Vector3(0.40, 0.11, 0.30), std(Color(0.20, 0.42, 0.30), 0.8), Vector3(0, 20, 0))
	cyl(books, Vector3(0.42, 0.07, 0.12), 0.065, 0.62, MAT["canvas"], Vector3(90, 0, 24), 10)
	register_pop(books, 2.62)
	# coin piles — appear at دهب 5.49s
	var coins := Node3D.new()
	coins.position = Vector3(-32.75, 0, 1.3)
	root.add_child(coins)
	for i in range(9):
		cyl(coins, Vector3(hashf(i, 3) * 0.7 - 0.35, 0.03 + hashf(i, 4) * 0.10, hashf(i, 5) * 0.5 - 0.25),
			0.075, 0.028, MAT["gold"], Vector3(hashf(i, 6) * 24 - 12, 0, hashf(i, 7) * 24 - 12), 14)
	register_pop(coins, 5.49)
	# tumbleweed for حراسة 6.52s empty-desert beat
	tumbleweed = MeshInstance3D.new()
	tumbleweed.mesh = rock_meshes[4]
	tumbleweed.material_override = MAT["frond_dry"]
	tumbleweed.scale = Vector3.ONE * 0.55
	tumbleweed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(tumbleweed)

	# ===== ZONE B: Suez canal (x=-17) — water close & VISIBLE =====
	var canal := Node3D.new()
	canal.position = Vector3(-16.2, 0, -5.1)
	canal.rotation_degrees.y = 9
	root.add_child(canal)
	var wshader := Shader.new()
	wshader.code = "shader_type spatial;\nrender_mode specular_schlick_ggx;\nuniform float t = 0.0;\nuniform float boost = 0.0;\nvoid fragment(){\n float w1 = sin(UV.x*160.0 + t*1.9 + sin(UV.y*70.0+t)*1.6);\n float w2 = sin(UV.y*220.0 - t*2.6 + UV.x*55.0);\n float w3 = sin((UV.x+UV.y)*90.0 - t*1.2);\n float glint = smoothstep(0.82, 1.0, w1*w2) + smoothstep(0.93, 1.0, w3)*0.6;\n vec3 deep = vec3(0.02,0.16,0.28);\n vec3 lite = vec3(0.07,0.36,0.44);\n ALBEDO = mix(deep, lite, UV.y*0.75 + w3*0.10);\n ROUGHNESS = 0.10;\n SPECULAR = 0.95;\n EMISSION = vec3(1.0,0.58,0.26)*glint*(0.34+boost);\n}\n"
	water_mat = ShaderMaterial.new()
	water_mat.shader = wshader
	var water := box(canal, Vector3(0, 0.04, 0), Vector3(23, 0.08, 7.4), water_mat, Vector3.ZERO, false)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box(canal, Vector3(0, 0.17, 4.15), Vector3(23, 0.36, 1.0), MAT["sandstone"])
	box(canal, Vector3(0, 0.24, -4.15), Vector3(23, 0.5, 1.0), MAT["sandstone"])
	box(canal, Vector3(0, 0.06, 4.55), Vector3(23, 0.14, 0.7), MAT["planks"])
	for i in range(10):
		cyl(canal, Vector3(-10.5 + i * 2.35, 0.42, 3.55), 0.09, 0.85, MAT["pole"], Vector3.ZERO, 8)
		if i < 9:
			beam(canal, Vector3(-10.5 + i * 2.35, 0.78, 3.55), Vector3(-10.5 + (i + 1) * 2.35, 0.70, 3.55), 0.02, MAT["rope"], 5)
	# wooden jetty into the water
	for i in range(5):
		box(canal, Vector3(2.2, 0.30, 3.1 - i * 0.55), Vector3(1.7, 0.09, 0.5), MAT["planks"])
	for px in [1.5, 2.9]:
		cyl(canal, Vector3(px, 0.1, 0.9), 0.07, 0.7, MAT["pole"], Vector3.ZERO, 8)
	# reeds along both banks
	var reeds: Array = []
	var reed_cols: Array = []
	for i in range(140):
		var lx := -11.0 + hashf(i, 61) * 22.0
		var side := 1.0 if i % 2 == 0 else -1.0
		var lz := side * (3.05 + hashf(i, 62) * 0.55)
		var wp := canal.to_global(Vector3(lx, 0, lz)) if false else Vector3.ZERO
		var s := 0.42 + hashf(i, 63) * 0.42
		var b := Basis(Vector3.UP, hashf(i, 64) * TAU).scaled(Vector3(s, s * 1.35, s))
		reeds.append(Transform3D(b, Vector3(lx, 0.02, lz)))
		reed_cols.append(Color(0.75 + hashf(i, 65) * 0.4, 1.0, 0.7))
	multimesh(canal, tuft_mesh, MAT["reed"], reeds, reed_cols)
	# felucca with lateen sail (hero boat)
	boat = Node3D.new()
	boat.position = Vector3(-19.0, 0.16, -5.35)
	boat.rotation_degrees.y = 16
	root.add_child(boat)
	box(boat, Vector3(0, 0.34, 0), Vector3(4.4, 0.62, 1.25), MAT["planks"])
	box(boat, Vector3(0, 0.68, 0), Vector3(4.5, 0.10, 1.35), MAT["pole"])
	box(boat, Vector3(2.45, 0.58, 0), Vector3(1.15, 0.46, 0.85), MAT["planks"], Vector3(0, 0, 20))
	box(boat, Vector3(-2.45, 0.58, 0), Vector3(1.15, 0.46, 0.85), MAT["planks"], Vector3(0, 0, -20))
	beam(boat, Vector3(2.85, 0.85, 0), Vector3(3.35, 1.55, 0), 0.04, MAT["pole"], 7)
	beam(boat, Vector3(0, 0.6, 0), Vector3(0.18, 3.9, 0), 0.05, MAT["pole"], 8)
	beam(boat, Vector3(-1.95, 0.95, 0), Vector3(1.75, 3.75, 0), 0.04, MAT["pole"], 8)
	beam(boat, Vector3(0.18, 3.9, 0), Vector3(2.6, 0.8, 0), 0.014, MAT["rope"], 5)
	beam(boat, Vector3(0.18, 3.9, 0), Vector3(-2.6, 0.8, 0), 0.014, MAT["rope"], 5)
	var sail_st := SurfaceTool.new()
	sail_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sail_vs := [Vector3(-1.88, 1.05, 0.03), Vector3(1.68, 3.66, 0.03), Vector3(0.72, 1.05, 0.30)]
	var sail_uv := [Vector2(0, 0), Vector2(1, 1), Vector2(0.72, 0)]
	for i in range(3):
		sail_st.set_normal(Vector3(0, 0, 1))
		sail_st.set_uv(sail_uv[i])
		sail_st.add_vertex(sail_vs[i])
	var sail := MeshInstance3D.new()
	sail.mesh = sail_st.commit()
	var sail_mat := tex_mat("sail", Vector2.ONE, Color(1.12, 1.08, 1.0))
	sail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sail.material_override = sail_mat
	boat.add_child(sail)
	crate(boat, Vector3(-1.15, 0.72, 0), 0.55, 8)
	sack_pile(boat, Vector3(1.15, 0.72, 0), 77)
	lantern_prop(boat, Vector3(-2.3, 0.78, 0))
	flag_boat = flag(boat, Vector3(0.18, 3.55, 0), 0.85, "flag_uk", 0.72)
	register_pop(flag_boat, 13.02, "rise")
	# second small felucca far bank
	boat2 = Node3D.new()
	boat2.position = Vector3(-11.5, 0.12, -7.6)
	boat2.rotation_degrees.y = -168
	boat2.scale = Vector3.ONE * 0.72
	root.add_child(boat2)
	box(boat2, Vector3(0, 0.34, 0), Vector3(4.2, 0.6, 1.2), MAT["planks"])
	beam(boat2, Vector3(0, 0.6, 0), Vector3(0.15, 3.6, 0), 0.05, MAT["pole"], 8)
	beam(boat2, Vector3(-1.8, 0.9, 0), Vector3(1.6, 3.45, 0), 0.04, MAT["pole"], 8)
	var sail2 := MeshInstance3D.new()
	sail2.mesh = sail.mesh
	sail2.material_override = sail_mat
	sail2.scale = Vector3.ONE * 0.94
	boat2.add_child(sail2)
	# distant steamer silhouette — Suez traffic
	steamer = Node3D.new()
	steamer.position = Vector3(-24, 0.1, -19.5)
	steamer.scale = Vector3.ONE * 0.85
	root.add_child(steamer)
	box(steamer, Vector3(0, 0.7, 0), Vector3(11, 1.5, 1.9), std(Color(0.16, 0.15, 0.17), 0.7))
	box(steamer, Vector3(-0.6, 1.85, 0), Vector3(5.6, 0.9, 1.5), std(Color(0.88, 0.85, 0.80), 0.8))
	cyl(steamer, Vector3(0.9, 3.1, 0), 0.42, 2.4, std(Color(0.12, 0.11, 0.12), 0.7), Vector3.ZERO, 12)
	cyl(steamer, Vector3(-2.1, 3.1, 0), 0.42, 2.4, std(Color(0.12, 0.11, 0.12), 0.7), Vector3.ZERO, 12)
	beam(steamer, Vector3(4.4, 1.4, 0), Vector3(4.4, 4.6, 0), 0.06, MAT["pole"], 6)
	beam(steamer, Vector3(-4.6, 1.4, 0), Vector3(-4.6, 4.2, 0), 0.06, MAT["pole"], 6)
	for i in range(6):
		var sm := sph(steamer, Vector3(0.9, 4.6, 0), Vector3(0.7, 0.6, 0.7), alpha_mat(Color(0.30, 0.29, 0.30, 0.30)))
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smoke.append([sm, float(i) / 6.0, Vector3(0.9, 4.6, 0), 1.0])
	palm(root, Vector3(-22.6, 0, -2.6), 5.6, 0.35, 21)
	palm(root, Vector3(-11.4, 0, -3.0), 6.2, -0.5, 22)
	palm(root, Vector3(-14.2, 0, -11.8), 5.2, 0.3, 23)
	palm(root, Vector3(-20.8, 0, -11.2), 4.7, -0.35, 24)
	palm(root, Vector3(-8.9, 0, -8.6), 5.4, 0.45, 25)
	crate(root, Vector3(-13.2, 0, -1.9), 0.6, 18)
	barrel(root, Vector3(-12.45, 0, -2.25))
	sack_pile(root, Vector3(-21.3, 0, -1.7), 83)
	# red revolt banner — rises at الثورة 11.25s
	banner = flag(root, Vector3(-13.35, 0, -2.9), 3.3, "banner_red", 1.5)
	register_pop(banner, 11.25, "rise")
	# mission map board — pops at مهمته 8.67s
	var mapb := Node3D.new()
	mapb.position = Vector3(-17.75, 0, 2.15)
	mapb.scale = Vector3.ONE * 0.85
	mapb.rotation_degrees.y = -14
	root.add_child(mapb)
	beam(mapb, Vector3(-0.45, 0, 0), Vector3(-0.45, 1.25, 0), 0.035, MAT["pole"], 7)
	beam(mapb, Vector3(0.45, 0, 0), Vector3(0.45, 1.25, 0), 0.035, MAT["pole"], 7)
	box(mapb, Vector3(0, 0.92, 0), Vector3(1.15, 0.82, 0.05), MAT["canvas"])
	box(mapb, Vector3(0, 0.92, 0.035), Vector3(0.95, 0.62, 0.015), std(Color(0.92, 0.84, 0.66), 0.95))
	box(mapb, Vector3(-0.18, 0.98, 0.05), Vector3(0.55, 0.07, 0.01), std(Color(0.25, 0.45, 0.62), 0.9), Vector3(0, 0, -18))
	sph(mapb, Vector3(0.22, 0.80, 0.06), Vector3(0.11, 0.11, 0.05), std(Color(0.75, 0.18, 0.16), 0.7))
	register_pop(mapb, 8.67)

	# ===== ZONE C: dense Bedouin camp (x=0..7) =====
	tent(root, Vector3(-1.6, 0, -4.9), 4.8, 3.7, 2.6, 32, "tent_red")
	tent(root, Vector3(5.0, 0, -4.5), 4.0, 3.1, 2.25, -28, "tent_blue")
	tent(root, Vector3(-6.6, 0, -3.6), 3.4, 2.7, 2.0, 40, "tent_brown")
	tent(root, Vector3(8.6, 0, -3.9), 3.1, 2.5, 1.85, -44, "tent_black")
	tent(root, Vector3(1.9, 0, -8.3), 3.7, 2.9, 2.1, 12, "tent_brown")
	# carpets (patterned rug texture)
	var rug_mat := tex_mat("rug", Vector2.ONE)
	box(root, Vector3(1.7, 0.03, -0.9), Vector3(4.6, 0.05, 2.5), rug_mat, Vector3(0, 4, 0))
	box(root, Vector3(-3.4, 0.03, 0.6), Vector3(3.0, 0.05, 1.9), rug_mat, Vector3(0, -11, 0))
	box(root, Vector3(5.6, 0.03, 0.4), Vector3(2.6, 0.05, 1.7), rug_mat, Vector3(0, 17, 0))
	# cushions on carpet
	for i in range(5):
		box(root, Vector3(0.1 + i * 0.85, 0.16, -1.85), Vector3(0.62, 0.26, 0.5),
			std([Color(0.62, 0.20, 0.22), Color(0.20, 0.32, 0.55), Color(0.78, 0.52, 0.20)][i % 3], 0.95),
			Vector3(0, hashf(i, 8) * 30 - 15, 0))
	# campfire: stone ring, logs, flames, kettle tripod, embers, smoke
	for i in range(9):
		var a := TAU * i / 9.0
		rock(root, Vector3(0.4 + cos(a) * 0.46, 0.10, 2.45 + sin(a) * 0.46), Vector3(0.34, 0.26, 0.34), 300 + i)
	for i in range(5):
		var a2 := TAU * i / 5.0
		beam(root, Vector3(0.4 + cos(a2) * 0.34, 0.05, 2.45 + sin(a2) * 0.34),
			Vector3(0.4, 0.30, 2.45), 0.045, MAT["pole"], 6)
	cyl(root, Vector3(0.4, 0.20, 2.45), 0.19, 0.44, emissive(Color(1.0, 0.42, 0.10), 2.8), Vector3.ZERO, 10, 0.03)
	cyl(root, Vector3(0.4, 0.30, 2.45), 0.105, 0.54, emissive(Color(1.0, 0.78, 0.30), 3.4), Vector3.ZERO, 10, 0.015)
	for i in range(3):
		var a3 := TAU * i / 3.0 + 0.5
		beam(root, Vector3(0.4 + cos(a3) * 0.55, 0, 2.45 + sin(a3) * 0.55), Vector3(0.4, 1.05, 2.45), 0.025, MAT["iron"], 6)
	sph(root, Vector3(0.4, 0.72, 2.45), Vector3(0.34, 0.30, 0.34), MAT["iron"])
	cyl(root, Vector3(0.58, 0.80, 2.45), 0.035, 0.22, MAT["iron"], Vector3(0, 0, -42), 8)
	fire_light = OmniLight3D.new()
	fire_light.position = Vector3(0.4, 0.9, 2.45)
	fire_light.light_color = Color(1.0, 0.62, 0.30)
	fire_light.light_energy = 1.5
	fire_light.omni_range = 7.0
	root.add_child(fire_light)
	for i in range(7):
		var sm := sph(root, Vector3(0.4, 0.8, 2.45), Vector3(0.3, 0.4, 0.3), alpha_mat(Color(0.86, 0.83, 0.80, 0.13)))
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smoke.append([sm, float(i) / 7.0, Vector3(0.4, 0.8, 2.45), 0.55])
	for i in range(14):
		var em := sph(root, Vector3(0.4, 0.4, 2.45), Vector3.ONE * 0.035, emissive(Color(1.0, 0.62, 0.20), 3.0))
		em.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		embers.append([em, hashf(i, 91), hashf(i, 92) * TAU])
	# camp clutter: crates, barrels, pots, jars, sacks, trough, saddle stand
	crate(root, Vector3(4.0, 0, 1.55), 0.58, -12)
	crate(root, Vector3(4.55, 0, 0.95), 0.46, 20)
	crate(root, Vector3(4.05, 0.58, 1.5), 0.42, 6)
	barrel(root, Vector3(-4.1, 0, 1.35))
	barrel(root, Vector3(-4.75, 0, 0.85))
	pot(root, Vector3(3.15, 0, 1.9), 0.58, Color(0.62, 0.36, 0.24))
	pot(root, Vector3(3.7, 0, 2.15), 0.44, Color(0.48, 0.32, 0.26))
	pot(root, Vector3(-2.2, 0, 1.75), 0.5, Color(0.55, 0.34, 0.22))
	pot(root, Vector3(6.3, 0, 1.3), 0.62, Color(0.62, 0.36, 0.24))
	sack_pile(root, Vector3(-5.3, 0, -1.2), 95)
	sack_pile(root, Vector3(7.2, 0, -0.9), 97)
	box(root, Vector3(-3.8, 0.22, 3.2), Vector3(1.5, 0.42, 0.55), MAT["planks"], Vector3(0, 9, 0))
	box(root, Vector3(-3.8, 0.42, 3.2), Vector3(1.35, 0.05, 0.42), std(Color(0.10, 0.34, 0.44), 0.25), Vector3(0, 9, 0))
	beam(root, Vector3(6.9, 0, 2.2), Vector3(6.9, 0.95, 2.2), 0.04, MAT["pole"], 7)
	beam(root, Vector3(7.7, 0, 2.2), Vector3(7.7, 0.95, 2.2), 0.04, MAT["pole"], 7)
	box(root, Vector3(7.3, 1.02, 2.2), Vector3(0.95, 0.22, 0.55), tex_mat("tent_red", Vector2.ONE), Vector3(0, 0, 3))
	lantern_prop(root, Vector3(2.95, 0, 1.0))
	lantern_prop(root, Vector3(-0.85, 0, -2.0))
	lantern_prop(root, Vector3(5.9, 0, -1.6))
	# lantern poles + hanging lanterns + clothesline
	for lp in [Vector3(-2.9, 0, -1.4), Vector3(4.6, 0, -1.9)]:
		beam(root, lp, lp + Vector3(0, 2.5, 0), 0.04, MAT["pole"], 7)
		beam(root, lp + Vector3(0, 2.5, 0), lp + Vector3(0.75, 2.5, 0.3), 0.03, MAT["pole"], 6)
		hanging_lantern(root, lp + Vector3(0.75, 2.5, 0.3), lp.x)
	beam(root, Vector3(-5.6, 0, -2.2), Vector3(-5.6, 2.1, -2.2), 0.04, MAT["pole"], 7)
	beam(root, Vector3(-2.9, 2.45, -1.4), Vector3(-5.6, 2.05, -2.2), 0.015, MAT["rope"], 5)
	for i in range(3):
		var cf := float(i) / 2.0
		var cp := Vector3(-2.9, 2.45, -1.4).lerp(Vector3(-5.6, 2.05, -2.2), 0.22 + cf * 0.56)
		box(root, cp + Vector3(0, -0.42, 0), Vector3(0.62, 0.82, 0.03),
			tex_mat(["tent_blue", "tent_red", "tent_brown"][i], Vector2.ONE), Vector3(0, 14, 2))
	# low fence + rope around camp front
	for i in range(7):
		var fx := -6.5 + i * 2.3
		beam(root, Vector3(fx, 0, 4.3), Vector3(fx, 0.62, 4.3), 0.035, MAT["pole"], 6)
		if i < 6:
			beam(root, Vector3(fx, 0.58, 4.3), Vector3(fx + 2.3, 0.52, 4.3), 0.016, MAT["rope"], 5)
	palm(root, Vector3(7.0, 0, -6.0), 6.0, -0.45, 31)
	palm(root, Vector3(-8.8, 0, -6.6), 5.0, 0.4, 32)
	palm(root, Vector3(10.2, 0, -5.2), 5.5, -0.3, 33)
	# Arabic scroll prop — pops at عربي 15.78s
	var ascroll := Node3D.new()
	ascroll.position = Vector3(0.62, 0.72, 0.95)
	ascroll.scale = Vector3.ONE * 0.72
	ascroll.rotation_degrees = Vector3(-24, -18, 0)
	root.add_child(ascroll)
	box(ascroll, Vector3.ZERO, Vector3(0.72, 0.5, 0.02), std(Color(0.93, 0.86, 0.68), 0.95))
	for i in range(4):
		box(ascroll, Vector3(0, 0.15 - i * 0.10, 0.015), Vector3(0.55 - i * 0.06, 0.028, 0.01), std(Color(0.25, 0.20, 0.16), 0.9))
	register_pop(ascroll, 15.78)

	# ===== ZONE D: Wadi Sadr ambush pass (x=19) — jagged walls closing in =====
	for i in range(17):
		var x := 11.0 + i * 1.12
		var hh := 5.2 + hashf(i, 41) * 3.8
		rock(root, Vector3(x, hh * 0.18, -5.6 - hashf(i, 42) * 1.5), Vector3(4.8, hh * 0.72, 4.0), 400 + i, MAT["rock_red"] if i % 3 == 0 else MAT["rock"])
		rock(root, Vector3(x + 0.55, hh * 0.42, -7.6), Vector3(3.9, hh * 0.85, 3.4), 430 + i, MAT["rock_dark"])
	for i in range(11):
		var x := 12.0 + i * 1.65
		var hh := 1.15 + hashf(i, 51) * 1.35
		rock(root, Vector3(x, hh * 0.22, 7.4 + hashf(i, 52) * 1.3), Vector3(3.1, hh, 2.9), 460 + i)
	# ambush cover rocks (tribesmen rise from behind these at كمين 25.78s)
	rock(root, Vector3(17.3, 0.42, -2.35), Vector3(2.1, 1.45, 1.6), 501, MAT["rock_dark"])
	rock(root, Vector3(21.7, 0.62, -2.5), Vector3(2.6, 2.0, 1.9), 502, MAT["rock_dark"])
	rock(root, Vector3(14.8, 0.28, 4.6), Vector3(1.5, 0.9, 1.2), 503)
	rock(root, Vector3(24.6, 0.38, 4.4), Vector3(1.8, 1.2, 1.5), 504)
	rock(root, Vector3(20.6, 0.22, 3.8), Vector3(1.2, 0.75, 1.0), 505)
	dead_tree(root, Vector3(14.6, 0, -3.1), 3.1, 9)
	dead_tree(root, Vector3(24.9, 0, -3.4), 2.7, 10)
	# bleached bones in the pass
	for i in range(4):
		beam(root, Vector3(16.4 + i * 0.22, 0.03, 1.9), Vector3(16.4 + i * 0.22, 0.34, 2.25), 0.028, std(Color(0.90, 0.86, 0.76), 0.9), 6)
	sph(root, Vector3(17.65, 0.14, 2.05), Vector3(0.34, 0.28, 0.42), std(Color(0.90, 0.86, 0.76), 0.9))

	# ===== ZONE E: Warren investigation (x=37) =====
	tent(root, Vector3(40.6, 0, -5.0), 3.8, 3.0, 2.15, -32, "tent_brown")
	tent(root, Vector3(33.2, 0, -5.4), 3.0, 2.4, 1.8, 38, "tent_black")
	box(root, Vector3(37.6, 0.03, -1.1), Vector3(3.4, 0.05, 2.0), rug_mat, Vector3(0, -6, 0))
	crate(root, Vector3(35.1, 0, -2.3), 0.6, 24)
	crate(root, Vector3(35.85, 0, -2.8), 0.48, -8)
	crate(root, Vector3(35.15, 0.6, -2.35), 0.44, 12)
	barrel(root, Vector3(39.7, 0, 1.7))
	barrel(root, Vector3(40.35, 0, 1.15))
	pot(root, Vector3(38.6, 0, 2.0), 0.5, Color(0.55, 0.34, 0.22))
	sack_pile(root, Vector3(34.2, 0, 1.9), 111)
	lantern_prop(root, Vector3(36.15, 0, 1.2))
	# investigation fire pit: living detail for 30-33s before Warren enters
	for i in range(8):
		var fa := TAU * i / 8.0
		rock(root, Vector3(36.25 + cos(fa) * 0.42, 0.09, 2.25 + sin(fa) * 0.42), Vector3(0.30, 0.24, 0.30), 620 + i)
	for i in range(4):
		var fa2 := TAU * i / 4.0 + 0.4
		beam(root, Vector3(36.25 + cos(fa2) * 0.30, 0.05, 2.25 + sin(fa2) * 0.30), Vector3(36.25, 0.28, 2.25), 0.04, MAT["pole"], 6)
	cyl(root, Vector3(36.25, 0.18, 2.25), 0.16, 0.40, emissive(Color(1.0, 0.42, 0.10), 2.6), Vector3.ZERO, 10, 0.03)
	cyl(root, Vector3(36.25, 0.27, 2.25), 0.09, 0.50, emissive(Color(1.0, 0.78, 0.30), 3.2), Vector3.ZERO, 10, 0.015)
	for i in range(5):
		var fsm := sph(root, Vector3(36.25, 0.65, 2.25), Vector3(0.3, 0.4, 0.3), alpha_mat(Color(0.86, 0.83, 0.80, 0.13)))
		fsm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smoke.append([fsm, float(i) / 5.0, Vector3(36.25, 0.65, 2.25), 0.45])
	# drooping British flag — droops at بريطانيا 31.06s (animated in _update)
	flag_e = flag(root, Vector3(39.3, 0, -2.6), 3.2, "flag_uk", 1.3)
	# footprint trail Warren reads; highlight discs pop at يحقق 34.93s
	var prints := Node3D.new()
	root.add_child(prints)
	for i in range(12):
		var fx := 33.7 + i * 0.44
		var fz := 0.95 + sin(i * 1.7) * 0.16 + (0.15 if i % 2 == 0 else -0.15)
		var fp := cyl(prints, Vector3(fx, 0.015, fz), 0.09, 0.02, alpha_mat(Color(0.28, 0.19, 0.11, 0.6)), Vector3.ZERO, 12)
		fp.scale = Vector3(1.7, 1, 0.8)
		fp.rotation_degrees.y = -12
		fp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hl := Node3D.new()
	root.add_child(hl)
	for i in range(6):
		var fx2 := 35.6 + i * 0.44
		var fz2 := 0.95 + sin((i + 4) * 1.7) * 0.16
		var ring := cyl(hl, Vector3(fx2, 0.03, fz2), 0.135, 0.015, emissive(Color(0.95, 0.66, 0.26), 0.45), Vector3.ZERO, 18)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	register_pop(hl, 34.93)
	palm(root, Vector3(42.6, 0, -6.6), 5.6, -0.4, 71)
	palm(root, Vector3(31.8, 0, -6.9), 4.9, 0.45, 72)
	rock(root, Vector3(33.3, 0.5, 3.2), Vector3(2.4, 1.6, 1.9), 601)
	rock(root, Vector3(41.9, 0.65, 2.9), Vector3(2.8, 2.0, 2.2), 602)

	# ===== ZONE F: finale dune (47,-6) crest y~1.9 =====
	dead_tree(root, Vector3(49.3, 1.35, -7.6), 3.0, 15)
	rock(root, Vector3(45.6, 1.15, -8.2), Vector3(1.9, 1.4, 1.6), 652)
	rock(root, Vector3(48.9, 1.55, -4.2), Vector3(1.5, 1.1, 1.3), 653)
	rock(root, Vector3(43.8, 0.55, -5.6), Vector3(2.2, 1.6, 1.8), 654)
	palm(root, Vector3(52.4, 0.7, -10.6), 4.4, -0.5, 74)
	rock(root, Vector3(44.9, 0.7, -3.4), Vector3(2.6, 1.9, 2.1), 651)
	# distant camp lights for ثقة القبائل 40.12s
	var lights := Node3D.new()
	root.add_child(lights)
	for i in range(7):
		var lx := 42.5 + hashf(i, 121) * 9.0
		var lz := -13.5 - hashf(i, 122) * 3.5
		sph(lights, Vector3(lx, ground_height(lx, lz) + 0.55, lz), Vector3.ONE * 0.30, emissive(Color(1.0, 0.68, 0.32), 2.6))
	register_pop(lights, 40.12)

	# ---- atmosphere: dust motes, dust sheets, clouds, birds ----
	for i in range(60):
		var base := Vector3(-47.0 + hashf(i, 81) * 102.0, 0.35 + hashf(i, 82) * 2.8, -4.5 + hashf(i, 83) * 9.5)
		var m := sph(root, base, Vector3.ONE * (0.035 + hashf(i, 84) * 0.055), alpha_mat(Color(1.0, 0.85, 0.62, 0.34)))
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		motes.append([m, base, hashf(i, 85) * TAU])
	for i in range(7):
		var ds := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(11, 2.6)
		pm.orientation = PlaneMesh.FACE_Z
		ds.mesh = pm
		var dm := StandardMaterial3D.new()
		dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dm.albedo_texture = gen_tex("cloud")
		dm.albedo_color = Color(0.96, 0.78, 0.55, 0.16)
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dm.cull_mode = BaseMaterial3D.CULL_DISABLED
		ds.material_override = dm
		ds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ds)
		dust_sheets.append([ds, -44.0 + i * 15.0, hashf(i, 131) * TAU])
	for i in range(6):
		var cl := MeshInstance3D.new()
		var pm2 := PlaneMesh.new()
		pm2.size = Vector2(26 + hashf(i, 141) * 16.0, 7.5)
		pm2.orientation = PlaneMesh.FACE_Z
		cl.mesh = pm2
		var cm := StandardMaterial3D.new()
		cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cm.albedo_texture = gen_tex("cloud")
		cm.albedo_color = Color(1.0, 0.82, 0.66, 0.55)
		cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cm.cull_mode = BaseMaterial3D.CULL_DISABLED
		cl.material_override = cm
		cl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cl.position = Vector3(-48.0 + i * 19.0, 17.0 + hashf(i, 142) * 6.0, -46.0)
		root.add_child(cl)
		clouds.append([cl, cl.position.x])
	for i in range(6):
		var g := Node3D.new()
		root.add_child(g)
		var bm := std(Color(0.15, 0.13, 0.15), 0.9)
		beam(g, Vector3.ZERO, Vector3(-0.46, 0.11, 0), 0.028, bm, 5)
		beam(g, Vector3.ZERO, Vector3(0.46, 0.11, 0), 0.028, bm, 5)
		birds.append([g, -32.0 + i * 16.0, 9.5 + hashf(i, 91) * 3.5, -17.0 - i * 2.0, hashf(i, 92) * TAU])
	# puff pool (disguise / ambush / fall / gold vanish)
	for i in range(26):
		var pf := sph(root, Vector3(0, -5, 0), Vector3.ONE * 0.4, alpha_mat(Color(0.92, 0.78, 0.58, 0.15)))
		pf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pf.visible = false
		puffs.append(pf)
	# gold sparkle pool
	for i in range(22):
		var sp := sph(root, Vector3(0, -5, 0), Vector3.ONE * 0.024, emissive(Color(1.0, 0.68, 0.18), 1.3))
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.visible = false
		sparkles.append(sp)



	# ===== 360 dressing: no weak side (52 camera positions expose everything) =====
	# south foreground ridge + boulders under/behind camera paths
	for i in range(26):
		var x := -52.0 + i * 4.4 + hashf(i, 201) * 2.0
		var s := 0.7 + hashf(i, 202) * 1.5
		rock(root, Vector3(x, s * 0.18, 9.5 + hashf(i, 203) * 3.5), Vector3(s * 1.7, s, s * 1.3), 800 + i)
	for i in range(20):
		var x := -48.0 + i * 5.6 + hashf(i, 211) * 2.4
		var s := 0.9 + hashf(i, 212) * 1.8
		rock(root, Vector3(x, s * 0.16, -12.5 - hashf(i, 213) * 3.0), Vector3(s * 1.8, s * 1.1, s * 1.4), 840 + i, MAT["rock_red"] if i % 3 == 0 else MAT["rock"])
	# palm clusters filling every gap, both sides
	for pd in [[-26.5, -6.8, 5.4, 0.4], [-25.2, 5.8, 4.6, -0.5], [-6.2, 6.4, 5.0, 0.35], [9.8, 5.6, 5.6, -0.4],
			[27.5, -6.4, 5.2, 0.45], [28.8, 6.0, 4.7, -0.35], [41.8, 7.2, 5.0, 0.4], [-44.0, -5.4, 5.6, -0.45],
			[52.5, -4.6, 5.3, 0.3], [16.5, 8.8, 4.5, -0.5], [-13.5, 7.6, 4.8, 0.5], [36.5, 7.8, 4.6, -0.4]]:
		palm(root, Vector3(pd[0], 0, pd[1]), pd[2], pd[3], int(pd[0] * 3.0) + 900)
	# dead trees + extra tents silhouettes east/west ends
	dead_tree(root, Vector3(-27.8, 0, 3.4), 2.9, 21)
	dead_tree(root, Vector3(29.6, 0, -3.2), 3.2, 22)
	dead_tree(root, Vector3(51.8, 0.4, -9.5), 3.4, 23)
	tent(root, Vector3(-27.0, 0, -9.6), 3.6, 2.9, 2.1, 24, "tent_black")
	tent(root, Vector3(29.0, 0, -9.8), 3.9, 3.0, 2.2, -18, "tent_red")
	tent(root, Vector3(52.8, 0, -10.5), 3.4, 2.7, 1.95, 30, "tent_blue")
	# south-side props so reverse angles are dressed too
	crate(root, Vector3(-33.5, 0, 4.6), 0.58, 22)
	barrel(root, Vector3(-32.7, 0, 4.9))
	sack_pile(root, Vector3(-20.5, 0, 4.4), 131)
	crate(root, Vector3(1.8, 0, 5.6), 0.6, -16)
	pot(root, Vector3(3.1, 0, 5.3), 0.55, Color(0.62, 0.36, 0.24))
	barrel(root, Vector3(19.5, 0, 5.2))
	sack_pile(root, Vector3(37.5, 0, 4.7), 133)
	crate(root, Vector3(46.2, 0, 2.6), 0.56, 12)
	lantern_prop(root, Vector3(-24.5, 0, 2.8))
	lantern_prop(root, Vector3(27.8, 0, 2.6))
	# stone cairns / waymarkers along the whole route
	for i in range(9):
		var cx := -40.0 + i * 11.0
		rock(root, Vector3(cx, 0.28, 3.15), Vector3(0.85, 0.62, 0.8), 880 + i)
		rock(root, Vector3(cx, 0.68, 3.15), Vector3(0.58, 0.48, 0.55), 890 + i)
		rock(root, Vector3(cx, 0.98, 3.15), Vector3(0.36, 0.34, 0.36), 895 + i)

	# labelled in-world signs (signature device)
	for sd in [["SINAI 1882", Vector3(-31.8, 0, -2.6), -12.0], ["SUEZ CANAL", Vector3(-19.6, 0, -1.55), 9.0],
			["WADI SADR", Vector3(13.4, 0, 2.7), -8.0]]:
		var sg := Node3D.new()
		sg.position = sd[1]
		sg.rotation_degrees.y = sd[2]
		root.add_child(sg)
		beam(sg, Vector3(0, 0, 0), Vector3(0, 1.55, 0), 0.04, MAT["pole"], 7)
		box(sg, Vector3(0, 1.38, 0), Vector3(1.5, 0.42, 0.06), MAT["planks"])
		var lab := Label3D.new()
		lab.text = sd[0]
		lab.font_size = 96
		lab.pixel_size = 0.00155
		lab.modulate = Color(0.16, 0.10, 0.05)
		lab.position = Vector3(0, 1.38, 0.045)
		lab.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		sg.add_child(lab)

	for key in ["palmer", "bedouin", "guide", "sheikh_old", "sheikh_young", "warren", "companion",
			"tribesman1", "tribesman2", "tribesman3", "camel_a", "camel_c", "camel_e",
			"sacks", "chest", "scroll", "lantern"]:
		make_actor(root, key)

	cam = Camera3D.new()
	cam.fov = 58
	cam.far = 240
	add_child(cam)
	cam.current = true
	if still_at > 900.0:
		still_times = []
		for i in range(24):
			still_times.append(100.0 + i)
	if still_list.size() > 0:
		still_times = still_list
	if still_at >= 0.0:
		t = still_times[0] if still_at >= 50.0 else still_at
	_update(0.0)
	print("BUILD_MS=", Time.get_ticks_msec() - start_ms, " nodes=", get_tree().get_node_count())

# ---------- CAMERA: ~52 recorded positions, 12 shots, 2-5 keys/shot ----------
# [time, position, look target (face y~1.25, above captions), FOV 40-56]
# Hermite flow between keys + constant orbit sway/bob + push = never still.
# Dissolve-feel warm overlay ~12 frames at shot boundaries; zero hard cuts.
const CAM_KEYS := [
	[0.0, Vector3(-36.6, 1.85, 6.4), Vector3(-34.0, 1.22, 0.0), 52.0],
	[0.9, Vector3(-35.9, 1.70, 5.6), Vector3(-34.0, 1.25, 0.0), 48.0],
	[1.9, Vector3(-32.6, 1.65, 5.9), Vector3(-34.1, 1.18, -0.3), 50.0],
	[2.6, Vector3(-33.2, 1.55, 5.1), Vector3(-34.0, 1.28, 0.2), 44.0],
	[3.3, Vector3(-37.6, 2.15, 8.6), Vector3(-34.6, 1.05, -0.6), 54.0],
	[4.6, Vector3(-35.4, 1.60, 6.0), Vector3(-33.4, 0.95, 0.9), 50.0],
	[5.5, Vector3(-34.7, 1.35, 5.1), Vector3(-33.15, 0.72, 1.05), 44.0],
	[6.0, Vector3(-34.8, 1.45, 5.4), Vector3(-33.6, 0.95, 0.7), 46.0],
	[6.6, Vector3(-30.2, 2.65, 9.6), Vector3(-34.2, 1.0, -0.4), 56.0],
	[7.4, Vector3(-25.5, 2.45, 9.2), Vector3(-19.5, 1.15, -0.8), 54.0],
	[8.2, Vector3(-18.1, 1.65, 5.6), Vector3(-16.3, 1.28, 0.5), 44.0],
	[8.7, Vector3(-18.6, 1.75, 6.3), Vector3(-15.9, 1.05, 0.9), 48.0],
	[9.5, Vector3(-14.2, 1.70, 6.1), Vector3(-15.6, 1.10, 0.4), 48.0],
	[10.4, Vector3(-17.8, 1.80, 7.0), Vector3(-15.2, 1.12, -0.3), 52.0],
	[11.4, Vector3(-15.6, 1.90, 7.4), Vector3(-14.3, 1.15, -1.2), 52.0],
	[12.5, Vector3(-20.2, 3.00, 8.2), Vector3(-16.4, 1.35, -3.8), 56.0],
	[13.1, Vector3(-15.9, 2.05, 6.7), Vector3(-13.4, 1.20, -1.1), 48.0],
	[13.8, Vector3(-9.8, 2.00, 8.6), Vector3(-3.4, 1.12, -0.2), 54.0],
	[14.6, Vector3(-5.6, 1.80, 7.4), Vector3(-2.2, 1.15, 0.35), 52.0],
	[15.5, Vector3(-3.6, 1.65, 6.6), Vector3(-1.5, 1.18, 0.35), 48.0],
	[16.0, Vector3(-1.7, 1.60, 6.4), Vector3(0.1, 1.15, 0.2), 47.0],
	[16.9, Vector3(1.2, 1.65, 6.6), Vector3(1.1, 1.12, -0.2), 48.0],
	[17.6, Vector3(0.4, 1.55, 5.6), Vector3(-1.9, 1.25, 0.6), 44.0],
	[18.5, Vector3(-4.8, 1.65, 6.4), Vector3(-2.45, 1.22, 0.7), 46.0],
	[19.3, Vector3(-5.2, 1.75, 7.2), Vector3(-2.6, 1.05, 1.2), 50.0],
	[20.0, Vector3(-1.4, 1.60, 6.0), Vector3(0.4, 1.18, 0.4), 46.0],
	[20.8, Vector3(2.6, 1.55, 5.5), Vector3(1.7, 1.25, 0.2), 43.0],
	[21.6, Vector3(6.4, 1.65, 6.0), Vector3(4.65, 1.22, 0.9), 45.0],
	[22.6, Vector3(10.6, 2.10, 8.6), Vector3(15.4, 1.10, -0.2), 54.0],
	[23.6, Vector3(15.2, 1.70, 7.0), Vector3(17.6, 1.15, 0.0), 50.0],
	[24.6, Vector3(18.6, 1.60, 6.2), Vector3(19.6, 1.18, 0.0), 47.0],
	[25.3, Vector3(21.8, 1.75, 6.9), Vector3(19.7, 1.12, -0.5), 50.0],
	[25.9, Vector3(23.4, 2.35, 8.8), Vector3(19.5, 1.25, -1.0), 56.0],
	[26.8, Vector3(21.6, 1.70, 6.4), Vector3(19.45, 1.28, 0.0), 46.0],
	[27.6, Vector3(20.4, 1.60, 5.8), Vector3(19.3, 1.20, 0.1), 44.0],
	[28.2, Vector3(22.8, 2.05, 7.8), Vector3(19.2, 0.85, 0.4), 52.0],
	[28.9, Vector3(20.9, 1.35, 5.2), Vector3(18.75, 0.62, 1.55), 42.0],
	[29.6, Vector3(24.6, 2.45, 9.2), Vector3(20.2, 1.0, -0.4), 56.0],
	[30.5, Vector3(30.6, 2.20, 8.8), Vector3(36.8, 1.05, -0.4), 54.0],
	[31.6, Vector3(34.6, 1.80, 7.6), Vector3(37.4, 1.20, -0.8), 50.0],
	[32.6, Vector3(40.8, 1.80, 7.4), Vector3(36.6, 1.05, 0.4), 52.0],
	[33.5, Vector3(40.6, 1.95, 7.6), Vector3(38.0, 1.05, -0.6), 52.0],
	[34.2, Vector3(33.2, 1.75, 7.2), Vector3(35.6, 1.18, 0.1), 50.0],
	[35.0, Vector3(38.3, 1.55, 5.7), Vector3(36.8, 1.12, 0.2), 45.0],
	[35.8, Vector3(38.9, 1.30, 5.0), Vector3(36.6, 0.55, 0.8), 42.0],
	[36.6, Vector3(40.8, 2.10, 7.8), Vector3(38.6, 1.05, -0.6), 52.0],
	[37.8, Vector3(45.4, 2.95, 2.2), Vector3(47.0, 2.80, -6.0), 50.0],
	[38.9, Vector3(45.7, 2.85, 0.4), Vector3(47.0, 2.88, -6.0), 46.0],
	[40.2, Vector3(45.6, 3.05, 3.0), Vector3(46.95, 2.75, -6.0), 50.0],
	[41.5, Vector3(45.9, 3.00, 2.4), Vector3(47.0, 2.88, -6.0), 46.0],
	[42.4, Vector3(46.0, 2.95, 0.6), Vector3(47.0, 2.92, -6.0), 43.0],
	[43.2, Vector3(46.0, 3.05, 2.2), Vector3(47.0, 2.88, -6.0), 45.0],
	[43.9, Vector3(45.7, 3.20, 3.6), Vector3(46.95, 2.80, -6.0), 48.0],
]
const DISSOLVES := [2.6, 6.0, 8.6, 13.4, 17.6, 20.8, 25.2, 28.2, 31.0, 34.0, 36.6]
const SHAKES := [[20.77, 0.085], [25.78, 0.05], [28.06, 0.06]]

func cam_at(time: float) -> Array:
	var n := CAM_KEYS.size()
	if time <= CAM_KEYS[0][0]:
		return [CAM_KEYS[0][1], CAM_KEYS[0][2], CAM_KEYS[0][3]]
	if time >= CAM_KEYS[n - 1][0]:
		return [CAM_KEYS[n - 1][1], CAM_KEYS[n - 1][2], CAM_KEYS[n - 1][3]]
	var i := 0
	while i < n - 2 and time > CAM_KEYS[i + 1][0]:
		i += 1
	var t0: float = CAM_KEYS[i][0]
	var t1: float = CAM_KEYS[i + 1][0]
	var u := (time - t0) / (t1 - t0)
	var p0: Vector3 = CAM_KEYS[i][1]
	var p1: Vector3 = CAM_KEYS[i + 1][1]
	var l0: Vector3 = CAM_KEYS[i][2]
	var l1: Vector3 = CAM_KEYS[i + 1][2]
	var pm: Vector3 = CAM_KEYS[maxi(i - 1, 0)][1]
	var pp: Vector3 = CAM_KEYS[mini(i + 2, n - 1)][1]
	var lm: Vector3 = CAM_KEYS[maxi(i - 1, 0)][2]
	var lp: Vector3 = CAM_KEYS[mini(i + 2, n - 1)][2]
	var mp0 := (p1 - pm) * 0.5
	var mp1 := (pp - p0) * 0.5
	var ml0 := (l1 - lm) * 0.5
	var ml1 := (lp - l0) * 0.5
	var u2 := u * u
	var u3 := u2 * u
	var h00 := 2 * u3 - 3 * u2 + 1
	var h10 := u3 - 2 * u2 + u
	var h01 := -2 * u3 + 3 * u2
	var h11 := u3 - u2
	var pos := h00 * p0 + h10 * mp0 + h01 * p1 + h11 * mp1
	var look := h00 * l0 + h10 * ml0 + h01 * l1 + h11 * ml1
	var fov: float = lerpf(CAM_KEYS[i][3], CAM_KEYS[i + 1][3], u * u * (3.0 - 2.0 * u))
	return [pos, look, fov]

func idle(time: float, ph: float) -> float:
	return sin(time * 1.8 + ph) * 0.008

func ease_out(u: float) -> float:
	return 1.0 - pow(1.0 - clampf(u, 0.0, 1.0), 3.0)

func bump(time: float, t0: float, width: float) -> float:
	var d := (time - t0) / width
	return exp(-d * d)

# puff slots: [t0, center, spread] groups assigned by index ranges
func update_puffs(time: float) -> void:
	var events := [
		[19.58, Vector3(-1.7, 0.75, 1.0), 0.55, 0, 8],
		[25.78, Vector3(17.3, 0.9, -2.9), 0.7, 8, 4],
		[25.78, Vector3(21.7, 0.9, -3.0), 0.7, 12, 4],
		[28.06, Vector3(19.3, 0.4, 0.3), 0.8, 16, 5],
		[28.98, Vector3(18.75, 0.65, 1.6), 0.6, 21, 5],
		[28.98, Vector3(18.75, 0.65, 1.6), 0.85, 0, 6],
	]
	for ev in events:
		var age: float = time - ev[0]
		for k in range(ev[4]):
			var idx: int = ev[3] + k
			if idx >= puffs.size():
				continue
			var pf: MeshInstance3D = puffs[idx]
			if age < 0.0 or age > 0.85:
				if ev[0] > 28.5 or age > 0.85:
					pf.visible = false
				continue
			var u := age / 0.85
			var ang := hashf(idx, 7) * TAU
			var center: Vector3 = ev[1]
			pf.visible = true
			pf.position = center + Vector3(cos(ang) * ev[2] * u, u * 0.55 + hashf(idx, 8) * 0.2, sin(ang) * ev[2] * 0.6 * u)
			var sc := 0.30 + u * 0.72
			pf.scale = Vector3(sc, sc * 0.78, sc)
			pf.transparency = u * 0.92

func update_sparkles(time: float) -> void:
	# burst at دهب 5.49 + gentle glint while gold is on screen; burst at اتبخر 28.98
	for i in range(sparkles.size()):
		var sp: MeshInstance3D = sparkles[i]
		var ang := hashf(i, 21) * TAU
		var shown := false
		var pos := Vector3.ZERO
		var age := time - 5.49
		if age >= 0.0 and age < 0.9:
			var u := age / 0.9
			pos = Vector3(-32.85, 0.75, 1.25) + Vector3(cos(ang) * (0.25 + u * 0.75), u * 0.8 - u * u * 0.5, sin(ang) * 0.4)
			shown = true
		elif time >= 6.4 and time < 20.8 and fmod(time * 0.7 + hashf(i, 22), 1.0) < 0.10:
			pos = Vector3(-32.85 + cos(ang) * 0.45, 0.55 + hashf(i, 23) * 0.5, 1.25 + sin(ang) * 0.3)
			shown = true
		var age2 := time - 28.98
		if age2 >= 0.0 and age2 < 0.8:
			var u2 := age2 / 0.8
			pos = Vector3(18.75, 0.7, 1.6) + Vector3(cos(ang) * u2 * 0.8, u2 * 0.9, sin(ang) * 0.4)
			shown = true
		sp.visible = shown
		if shown:
			sp.position = pos

# multi-angle inspection stills: [scene_time, cam_pos, look] front/back/side/high/low per zone
const ANGLE_CAMS := [
	[5.7, Vector3(-33.9, 1.25, 4.6), Vector3(-32.85, 0.62, 1.25)],
	[5.7, Vector3(-31.5, 2.0, -6.5), Vector3(-34.0, 1.1, 0.5)],
	[5.7, Vector3(-27.5, 1.6, 1.5), Vector3(-34.0, 1.1, 0.3)],
	[5.7, Vector3(-34.0, 7.5, 7.5), Vector3(-34.0, 0.6, -0.5)],
	[12.8, Vector3(-20.6, 2.6, 8.8), Vector3(-16.6, 1.35, -5.6)],
	[12.8, Vector3(-14.0, 2.2, -13.5), Vector3(-17.0, 1.2, -3.0)],
	[12.8, Vector3(-9.5, 1.7, -1.0), Vector3(-16.5, 1.2, -3.5)],
	[12.8, Vector3(-17.0, 8.5, 4.0), Vector3(-17.0, 0.4, -6.0)],
	[19.8, Vector3(-1.4, 1.6, 6.0), Vector3(0.4, 1.18, 0.4)],
	[19.8, Vector3(3.5, 2.4, -9.5), Vector3(0.8, 1.1, 0.6)],
	[19.8, Vector3(9.5, 1.7, 1.8), Vector3(1.2, 1.1, 0.2)],
	[19.8, Vector3(1.5, 8.0, 6.5), Vector3(1.5, 0.5, -1.5)],
	[26.2, Vector3(23.4, 2.35, 8.8), Vector3(19.5, 1.25, -1.0)],
	[26.2, Vector3(19.5, 6.8, -11.5), Vector3(19.5, 0.9, 0.5)],
	[26.2, Vector3(11.5, 1.8, 1.2), Vector3(19.5, 1.2, -0.5)],
	[26.2, Vector3(19.5, 9.0, 5.5), Vector3(19.5, 0.5, -1.5)],
	[35.2, Vector3(38.3, 1.55, 5.7), Vector3(36.8, 1.12, 0.2)],
	[35.2, Vector3(35.0, 2.4, -9.5), Vector3(37.6, 1.1, 0.4)],
	[35.2, Vector3(44.5, 1.8, 1.6), Vector3(37.4, 1.1, 0.0)],
	[35.2, Vector3(37.6, 8.0, 6.0), Vector3(37.6, 0.5, -1.5)],
	[42.6, Vector3(45.6, 2.85, 2.6), Vector3(47.0, 2.92, -6.0)],
	[42.6, Vector3(50.5, 3.6, -12.5), Vector3(47.0, 2.6, -5.5)],
	[42.6, Vector3(54.5, 3.0, -4.5), Vector3(47.0, 2.7, -6.0)],
	[42.6, Vector3(47.0, 10.0, 3.5), Vector3(47.0, 1.8, -6.0)],
]

func _update(time: float) -> void:
	if time >= 100.0:
		var idx := clampi(int(time) - 100, 0, ANGLE_CAMS.size() - 1)
		_update(ANGLE_CAMS[idx][0])
		cam.position = ANGLE_CAMS[idx][1]
		cam.look_at(ANGLE_CAMS[idx][2], Vector3.UP)
		cam.fov = 52.0
		return
	t = time
	# --- camera: hermite keys + orbit sway + bob + push bias + shake ---
	var c := cam_at(time)
	var pos: Vector3 = c[0]
	var look: Vector3 = c[1]
	var dir := (look - pos).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	pos += side * sin(time * 0.83) * 0.11
	pos.y += sin(time * 1.13 + 1.7) * 0.05
	pos += dir * sin(time * 0.47) * 0.16  # continuous push/pull ~2%/s feel
	var shake := 0.0
	for sh in SHAKES:
		shake += sh[1] * bump(time, sh[0], 0.16)
	if shake > 0.001:
		pos += Vector3(sin(time * 61.0), sin(time * 53.0 + 2.0), 0) * shake
	cam.position = pos
	cam.look_at(look, Vector3.UP)
	cam.fov = c[2]
	# dissolve-feel overlay (~12 frames at shot boundaries)
	if dissolve_quad == null:
		dissolve_quad = MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(3.2, 5.6)
		dissolve_quad.mesh = qm
		var dm := StandardMaterial3D.new()
		dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dm.albedo_color = Color(1.0, 0.86, 0.66, 0.0)
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dm.no_depth_test = true
		dissolve_quad.material_override = dm
		dissolve_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cam.add_child(dissolve_quad)
		dissolve_quad.position = Vector3(0, 0, -0.6)
	var dalpha := 0.0
	for db in DISSOLVES:
		dalpha = maxf(dalpha, bump(time, db, 0.20) * 0.30)
	(dissolve_quad.material_override as StandardMaterial3D).albedo_color.a = dalpha
	# --- light: golden hour -> dusk finale; بكارثة flash/dip ---
	var dusk := smoothstep(38.0, 43.9, time)
	sun.light_energy = lerpf(1.66, 1.12, dusk) - bump(time, 20.77, 0.35) * 0.45
	sun.light_color = Color(1.0, lerpf(0.70, 0.52, dusk), lerpf(0.42, 0.30, dusk))
	sun.rotation_degrees.x = lerpf(-31.0, -23.0, dusk)
	if sky_mat:
		sky_mat.sky_top_color = Color(0.10, 0.34, 0.68).lerp(Color(0.05, 0.16, 0.42), dusk)
		sky_mat.sky_horizon_color = Color(0.94, 0.68, 0.46).lerp(Color(0.95, 0.46, 0.24), dusk)
		sky_mat.ground_horizon_color = Color(0.78, 0.44, 0.26).lerp(Color(0.64, 0.32, 0.18), dusk)
	if env_ref:
		env_ref.background_energy_multiplier = lerpf(0.82, 0.68, dusk)
		env_ref.fog_density = lerpf(0.0009, 0.0006, dusk)
		env_ref.adjustment_saturation = lerpf(1.18, 1.26, dusk)
	flash_light.light_energy = bump(time, 20.77, 0.22) * 2.6
	# --- animated world ---
	for fm in flag_mats:
		fm.set_shader_parameter("t", time)
	if water_mat:
		water_mat.set_shader_parameter("t", time)
		water_mat.set_shader_parameter("boost", bump(time, 12.65, 0.85) * 0.9)
	if boat:
		# felucca crosses prominently on قناة السويس 12.40s
		var cross := ease_out((time - 11.9) / 2.6)
		boat.position.x = lerpf(-21.5, -14.6, cross) + sin(time * 0.13) * 0.35
		boat.position.y = 0.14 + sin(time * 0.9) * 0.05
		boat.rotation_degrees.z = sin(time * 0.7) * 1.7
	if boat2:
		boat2.position.x = -11.5 + sin(time * 0.09 + 2.0) * 1.8
		boat2.position.y = 0.12 + sin(time * 0.8 + 1.0) * 0.04
		boat2.rotation_degrees.z = sin(time * 0.6 + 1.0) * 1.5
	if steamer:
		steamer.position.x = lerpf(-25.0, -13.0, clampf(time / DUR, 0.0, 1.0))
	if fire_light:
		fire_light.light_energy = 1.25 + sin(time * 11.0) * 0.16 + sin(time * 23.0) * 0.09 + bump(time, 20.77, 0.4) * 1.1
	for sd in smoke:
		var sm: MeshInstance3D = sd[0]
		var origin: Vector3 = sd[2]
		var big: float = sd[3]
		var cyc := fmod(time * 0.26 + sd[1], 1.0)
		sm.position = origin + Vector3(cyc * (0.9 + big) + sin(time * 1.3 + cyc * 5.0) * 0.09, cyc * (1.8 + big * 1.6), 0)
		var sc := (0.32 + cyc * 0.95) * (0.6 + big)
		sm.scale = Vector3(0.3, 0.4, 0.3) * sc * 2.2
		sm.transparency = cyc * 0.92
	for ed in embers:
		var em: MeshInstance3D = ed[0]
		var cyc2 := fmod(time * 0.55 + ed[1], 1.0)
		em.position = Vector3(0.4 + cos(ed[2]) * 0.16 * cyc2 + sin(time * 3.0 + ed[2]) * 0.05,
			0.42 + cyc2 * 1.15, 2.45 + sin(ed[2]) * 0.16 * cyc2)
		em.visible = time > 13.0 and time < 22.5
	for md in motes:
		var m: MeshInstance3D = md[0]
		var base: Vector3 = md[1]
		m.position = base + Vector3(sin(time * 0.32 + md[2]) * 0.85 + fmod(time * 0.14 + md[2], 3.0) - 1.5,
			sin(time * 0.45 + md[2] * 2.0) * 0.24, cos(time * 0.26 + md[2]) * 0.55)
	for ds in dust_sheets:
		var sheet: MeshInstance3D = ds[0]
		var sx: float = ds[1] + fmod(time * 0.55 + ds[2] * 4.0, 17.0) - 8.5
		sheet.position = Vector3(sx, 1.15 + sin(time * 0.4 + ds[2]) * 0.3, -2.5 + sin(ds[2]) * 3.5)
	for cd in clouds:
		(cd[0] as MeshInstance3D).position.x = cd[1] + sin(time * 0.021 + cd[1]) * 2.4 + time * 0.05
	for bd in birds:
		var g: Node3D = bd[0]
		var bx: float = bd[1] + fmod(time * 0.9 + bd[4] * 6.0, 28.0) - 14.0
		g.position = Vector3(bx, bd[2] + sin(time * 0.8 + bd[4]) * 0.5, bd[3])
		g.rotation_degrees.z = sin(time * 7.0 + bd[4] * 3.0) * 15.0
	for pd in palms:
		(pd[0] as Node3D).rotation.z = sin(time * 0.6 + pd[1]) * 0.007
	for hd in hang_lanterns:
		(hd[0] as Node3D).rotation.z = sin(time * 1.6 + hd[1]) * (0.07 + bump(time, 20.77, 0.5) * 0.35)
		(hd[0] as Node3D).rotation.x = cos(time * 1.3 + hd[1]) * 0.05
	# tumbleweed rolls through the empty desert on حراسة 6.52s
	if tumbleweed:
		var tu := clampf((time - 6.52) / 2.6, 0.0, 1.0)
		tumbleweed.visible = time >= 6.52 and time < 9.4
		tumbleweed.position = Vector3(lerpf(-38.5, -29.5, tu), 0.30 + absf(sin(tu * 14.0)) * 0.22, 2.1 - tu * 0.8)
		tumbleweed.rotation_degrees.z = -tu * 720.0
	# pop/rise props keyed to word times
	for pp in pop_props:
		var node: Node3D = pp[0]
		var t0: float = pp[1]
		var base_scale: Vector3 = pp[2]
		var base_pos: Vector3 = pp[3]
		var age := time - t0
		node.visible = age >= 0.0
		if age < 0.0:
			continue
		var u := clampf(age / 0.38, 0.0, 1.0)
		var overshoot := 1.0 + 0.16 * sin(u * PI) * (1.0 - u)
		node.scale = base_scale * (ease_out(u) * overshoot)
		if pp[4] == "rise":
			node.position = base_pos + Vector3(0, -0.85 * (1.0 - ease_out(u)), 0)
	# British flag droops on بريطانيا 31.06s (Britain unaware)
	if flag_e:
		var cloth: Node3D = flag_e.get_meta("cloth")
		cloth.rotation_degrees.z = -40.0 * ease_out((time - 31.06) / 1.3)
	update_puffs(time)
	update_sparkles(time)

	# ================= WORD-EVENT ACTOR TIMELINE =================
	# camels
	var camel_in := ease_out((time - 3.24) / 1.3)  # للصحراء 3.24 camel arrives
	place("camel_a", "camel_stand", Vector3(lerpf(-39.6, -36.7, camel_in), 0, -2.4),
		time >= 6.52, idle(time, 1.0) * 0.4 + (absf(sin(time * 5.0)) * 0.02 if time > 3.24 and time < 4.6 else 0.0))
	place("camel_c", "camel_kneel", Vector3(-4.05, 0, 2.75), true, idle(time, 2.0) * 0.3)
	place("camel_e", "camel_stand", Vector3(40.8, 0, 0.9), true, idle(time, 3.0) * 0.4)
	# chest: 3000 (4.75) in desert; empty ghost chest at اللغز 36.30
	if time < 29.0:
		place("chest", "chest", Vector3(-33.65, 0, 1.95), false, 0.0, pop_at(time, 4.75), time >= 4.75)
	else:
		place("chest", "chest", Vector3(38.35, 0, 0.95), false, 0.0, pop_at(time, 36.30), time >= 36.30, 0.0, 1.22)
	# scroll on ground at البعثة 32.34
	place("scroll", "scroll", Vector3(36.55, 0.02, 0.75), false, 0.0, pop_at(time, 32.34), time >= 32.34, -8.0)
	# lantern actor: camp, then Warren's at يحقق 34.93
	if time < 22.0:
		place("lantern", "lantern", Vector3(2.35, 0, 1.55), false, 0.0, pop_at(time, 18.41))
	else:
		place("lantern", "lantern", Vector3(37.85, 0, 1.35), false, 0.0, pop_at(time, 31.06), time >= 31.06)
	# gold sacks: دهب 5.49 pop -> wadi -> اتبخر 28.98 vanish -> ghost 36.30
	if time < 5.49:
		place("sacks", "gold_sacks", Vector3.ZERO, false, 0, 1, false)
	elif time < 20.9:
		place("sacks", "gold_sacks", Vector3(-32.85, 0, 1.25), false, 0.0, pop_at(time, 5.49))
	elif time < 28.98:
		place("sacks", "gold_sacks", Vector3(18.75, 0, 1.65), false, 0.0, pop_at(time, 25.78))
	elif time < 29.38:
		var vu := (time - 28.98) / 0.40
		place("sacks", "gold_sacks", Vector3(18.75, vu * 0.35, 1.65), false, 0.0, 1.0, true, vu * 14.0, 1.0 + vu * 0.7, 1.0 - vu * 0.88)
	elif time >= 36.30 and time < 38.7:
		place("sacks", "gold_sacks", Vector3(37.15, 0, 1.65), false, sin(time * 2.2) * 0.03,
			pop_at(time, 36.30), true, 0.0, 1.30 + sin(time * 5.0) * 0.12, 0.95)
	else:
		place("sacks", "gold_sacks", Vector3.ZERO, false, 0, 1, false)

	# Palmer the professor
	if time < 6.95:
		var pose := "palmer_proud"
		var p0 := 0.36  # 1882
		if time >= 6.52:
			pose = "palmer_shocked"  # حراسة: alone!
			p0 = 6.52
		elif time >= 4.75:
			pose = "palmer_scheming"  # 3000
			p0 = 4.75
		elif time >= 2.62:
			pose = "palmer_point"  # أستاذ
			p0 = 2.62
		place("palmer", pose, Vector3(-34.0, 0, 0.0), false, idle(time, 0.0), pop_at(time, p0))
	elif time < 13.45:
		var pose2 := "palmer_proud"
		var q0 := 7.91  # بالمر (name close-up)
		var flip2 := false
		if time >= 12.40:
			pose2 = "palmer_scheming"  # قناة السويس
			q0 = 12.40
		elif time >= 10.29:
			pose2 = "palmer_pleading"  # شيوخ: convincing
			q0 = 10.29
			flip2 = true
		elif time >= 8.67:
			pose2 = "palmer_point"  # مهمته
			q0 = 8.67
			flip2 = true
		place("palmer", pose2, Vector3(-16.3, 0, 0.6), flip2, idle(time, 0.5), pop_at(time, q0))
	elif time < 19.09:
		var pose3 := "palmer_point"
		var r0 := 15.44  # يتكلم عربي
		if time >= 17.59:
			pose3 = "palmer_scheming"  # فقرر... بذكاء
			r0 = 17.59
		elif time >= 16.89:
			pose3 = "palmer_proud"  # أصول الصحراء
			r0 = 16.89
		place("palmer", pose3, Vector3(-2.7, 0, 0.75), false, idle(time, 1.0), pop_at(time, r0))
	elif time < 19.58:
		# ويتنكر 19.09: steps behind the kneeling camel
		var u := ease_out((time - 19.09) / 0.49)
		place("palmer", "palmer_scheming", Vector3(lerpf(-2.7, -3.75, u), 0, lerpf(0.75, 2.15, u)),
			false, absf(sin(u * 9.0)) * 0.02, 1.0, u < 0.92)
	else:
		place("palmer", "palmer_proud", Vector3.ZERO, false, 0, 1, false)

	# Palmer disguised as Bedouin
	if time < 19.58:
		place("bedouin", "bedouin_stand", Vector3.ZERO, false, 0, 1, false)
	elif time < 20.09:
		place("bedouin", "bedouin_stand", Vector3(-1.55, 0, 0.95), false, idle(time, 1.4), pop_at(time, 19.58))  # بدوي pop
	elif time < 20.85:
		var u2 := ease_out((time - 20.09) / 0.76)  # وسطهم: into the circle
		var bx := lerpf(-1.55, 1.15, u2)
		place("bedouin", walk_pose(bx + 1.55), Vector3(bx, 0, lerpf(0.95, 0.55, u2)), false,
			absf(sin((bx + 1.55) / 1.24 * TAU * 2.0)) * 0.022)
	elif time < 21.30:
		place("bedouin", "bedouin_stand", Vector3(1.25, 0, 0.55), false, idle(time, 1.4),
			pop_at(time, 20.77), true, bump(time, 20.77, 0.3) * 6.0)  # بكارثة recoil
	elif time < 25.78:
		var u3 := clampf((time - 21.30) / 3.9, 0.0, 1.0)
		var bx2 := lerpf(13.6, 19.15, u3)
		place("bedouin", walk_pose(bx2 - 13.6), Vector3(bx2, 0, 0.1), false,
			absf(sin((bx2 - 13.6) / 1.24 * TAU * 2.0)) * 0.022)
	elif time < 28.06:
		place("bedouin", "bedouin_handsup", Vector3(19.35, 0, 0.1), false, sin(time * 9.0) * 0.007, pop_at(time, 25.78))
	elif time < 31.0:
		var fu := ease_out((time - 28.06) / 0.45)  # اتصفوا: falls
		place("bedouin", "bedouin_handsup", Vector3(19.35, -0.52 * fu, 0.1), false, 0.0, 1.0, true,
			76.0 * fu, 1.0 - 0.45 * fu)
	elif time < 36.6:
		place("bedouin", "bedouin_stand", Vector3.ZERO, false, 0, 1, false)
	else:
		var bow := 7.0 * ease_out((time - 42.15) / 0.8)  # ضحية للثقة
		place("bedouin", "bedouin_back", Vector3(47.0, 2.02, -6.0), false, idle(time, 2.2) * 0.5,
			pop_at(time, 38.70), true, bow, 0.82)

	# sheikhs: pop at شيوخ 10.29 (canal bank), camp circle, finale distant
	var nod := absf(sin(time * 3.4)) * 0.03 if time >= 15.78 and time < 16.9 else 0.0  # عربي nod
	if time < 10.29:
		place("sheikh_old", "sheikh_old", Vector3.ZERO, false, 0, 1, false)
		place("sheikh_young", "sheikh_young", Vector3.ZERO, false, 0, 1, false)
	elif time < 13.45:
		place("sheikh_old", "sheikh_old", Vector3(-14.55, 0, -0.7), true, idle(time, 2.0), pop_at(time, 10.29))
		place("sheikh_young", "sheikh_young", Vector3(-13.65, 0, -1.15), true, idle(time, 2.6), pop_at(time, 10.45))
	elif time < 21.3:
		var recoil := bump(time, 20.77, 0.3) * -7.0
		place("sheikh_old", "sheikh_old", Vector3(2.75, 0, -0.35), true, idle(time, 2.0) + nod, 1.0, true, recoil)
		place("sheikh_young", "sheikh_young", Vector3(3.55, 0, 0.55), true, idle(time, 2.6) + nod, 1.0, true, recoil)
	elif time >= 40.12:
		place("sheikh_old", "sheikh_old", Vector3(44.1, ground_height(44.1, -10.6), -10.6), false,
			idle(time, 2.0), pop_at(time, 40.12), true, 0.0, 0.8)
		place("sheikh_young", "sheikh_young", Vector3(45.2, ground_height(45.2, -11.2), -11.2), false,
			idle(time, 2.6), pop_at(time, 40.12), true, 0.0, 0.8)
	else:
		place("sheikh_old", "sheikh_old", Vector3.ZERO, false, 0, 1, false)
		place("sheikh_young", "sheikh_young", Vector3.ZERO, false, 0, 1, false)

	# the guide: watches -> اتغدر 21.46 turns -> leads -> betrays -> flees
	if time < 21.46:
		place("guide", "guide", Vector3(4.65, 0, 1.20), true, idle(time, 3.1), 1.0, true, bump(time, 20.77, 0.3) * 5.0)
	elif time < 22.2:
		place("guide", "guide", Vector3(4.45, 0, 0.85), false, idle(time, 3.1), pop_at(time, 21.46), true, -6.0)  # the turn
	elif time < 25.78:
		var u4 := clampf((time - 22.2) / 3.0, 0.0, 1.0)
		var gx := lerpf(15.6, 20.75, u4)
		place("guide", actor_walk_pose("guide", gx - 15.6), Vector3(gx, 0, -0.55), false,
			absf(sin((gx - 15.6) / 1.24 * TAU * 2.0)) * 0.024, 1.0, true, sin((gx - 15.6) / 0.62 * PI) * 1.6)
	elif time < 28.06:
		place("guide", "guide", Vector3(20.95, 0, -0.95), true, idle(time, 3.1), pop_at(time, 25.78), true, -5.0)
	else:
		var u5 := clampf((time - 28.06) / 1.5, 0.0, 1.0)
		var flee_x := lerpf(20.95, 26.2, u5)
		place("guide", actor_walk_pose("guide", flee_x - 20.95), Vector3(flee_x, 0, -0.4), false,
			absf(sin((flee_x - 20.95) / 1.24 * TAU * 2.0)) * 0.028, 1.0, time < 29.7, sin((flee_x - 20.95) / 0.62 * PI) * 1.8)

	# companion
	if time < 13.45:
		place("companion", "companion", Vector3(-15.45, 0, -1.55), false, idle(time, 4.0), 1.0, time >= 8.67)
	elif time < 21.3:
		place("companion", "companion", Vector3(-4.55, 0, -0.55), false, idle(time, 4.0) + nod, 1.0, true, bump(time, 20.77, 0.3) * 6.0)
	elif time < 25.78:
		var u7 := clampf((time - 21.3) / 3.9, 0.0, 1.0)
		var cx := lerpf(12.7, 18.15, u7)
		place("companion", actor_walk_pose("companion", cx - 12.7), Vector3(cx, 0, 0.85), false,
			absf(sin((cx - 12.7) / 1.24 * TAU * 2.0)) * 0.024, 1.0, true, sin((cx - 12.7) / 0.62 * PI) * 1.6)
	elif time < 28.06:
		place("companion", "companion", Vector3(17.95, 0, 1.05), false, sin(time * 8.0) * 0.006, pop_at(time, 25.78))
	elif time < 31.0:
		var fu2 := ease_out((time - 28.06) / 0.45)
		place("companion", "companion", Vector3(17.95, -0.48 * fu2, 1.05), false, 0.0, 1.0, true, -72.0 * fu2, 1.0 - 0.45 * fu2)
	elif time >= 34.11:
		place("companion", "companion", Vector3(38.45, 0, -0.3), true, idle(time, 4.0), pop_at(time, 34.41))
	else:
		place("companion", "companion", Vector3.ZERO, false, 0, 1, false)

	# Warren: enters at وارن 34.11, investigates يحقق 34.93
	if time < 34.11:
		place("warren", "warren", Vector3.ZERO, false, 0, 1, false)
	elif time < 35.0:
		var wu := ease_out((time - 34.11) / 0.89)
		place("warren", "warren", Vector3(lerpf(35.85, 36.85, wu), 0, 0.05), false,
			absf(sin(time * 5.6)) * 0.026, pop_at(time, 34.11), true, sin(time * 5.6) * 2.2)
	else:
		var kneel := bump(time, 35.35, 0.55)
		place("warren", "warren", Vector3(36.85, -0.16 * kneel, 0.05), false, idle(time, 4.6),
			1.0, true, 11.0 * kneel)

	# tribesmen: camp watcher, then كمين 25.78 rise from behind rocks
	if time < 21.3:
		place("tribesman3", "tribesman", Vector3(5.9, 0, -1.7), true, idle(time, 5.0), 1.0, time >= 13.45, bump(time, 20.77, 0.3) * -6.0)
		place("tribesman1", "tribesman", Vector3.ZERO, false, 0, 1, false)
		place("tribesman2", "tribesman", Vector3.ZERO, false, 0, 1, false)
	elif time < 29.6:
		var rise := ease_out((time - 25.78) / 0.48)
		var adv := ease_out((time - 28.06) / 0.8)
		place("tribesman1", "tribesman", Vector3(17.3, lerpf(-1.30, 0.0, rise), lerpf(-3.25, -1.9, adv)),
			false, idle(time, 5.4), pop_at(time, 25.78), time >= 25.78, 0.0, 0.92)
		place("tribesman2", "tribesman", Vector3(21.7, lerpf(-1.35, 0.0, rise), lerpf(-3.4, -2.0, adv)),
			true, idle(time, 5.9), pop_at(time, 25.90), time >= 25.78, 0.0, 0.92)
		place("tribesman3", "tribesman", Vector3(19.9, lerpf(-1.25, 0.0, rise), lerpf(-3.7, -2.3, adv)),
			false, idle(time, 6.3), pop_at(time, 26.02), time >= 25.78, 0.0, 0.88)
	elif time < 34.11:
		# aftermath watcher keeps 30-33s alive until Warren enters on his name
		place("tribesman1", "tribesman", Vector3(35.70, 0, 1.35), true, idle(time, 5.4), pop_at(time, 29.6), true, sin(time * 1.1) * 1.2, 0.94)
		place("tribesman2", "tribesman", Vector3(39.60, 0, -0.90), true, idle(time, 5.9), pop_at(time, 30.4), true, sin(time * 0.9 + 2.0) * 1.2, 0.90)
		place("tribesman3", "tribesman", Vector3.ZERO, false, 0, 1, false)
	else:
		place("tribesman1", "tribesman", Vector3.ZERO, false, 0, 1, false)
		place("tribesman2", "tribesman", Vector3.ZERO, false, 0, 1, false)
		place("tribesman3", "tribesman", Vector3.ZERO, false, 0, 1, false)

func _process(delta: float) -> void:
	frames += 1
	if range_from >= 0:
		_update(float(range_frame) / 30.0)
		range_frame += 1
		if range_frame >= range_to:
			get_tree().quit()
		return
	if still_at >= 0.0:
		var cur: float = still_times[still_idx] if still_at >= 50.0 else still_at
		_update(cur)
		if frames >= 3:
			var img := get_viewport().get_texture().get_image()
			var out := still_out % still_idx if still_at >= 50.0 else still_out
			img.save_png(out)
			print("STILL_SAVED ", out, " ", img.get_size())
			still_idx += 1
			frames = 0
			if still_at < 50.0 or still_idx >= still_times.size():
				get_tree().quit()
		return
	t += delta
	_update(t)
	if t >= DUR + 0.05:
		get_tree().quit()
