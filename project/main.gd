extends Node3D
# Goldsboro1961 — ONE connected night field world (Godot 3D) + drawn 2.5D soldiers.
# Softer/calmer lighting per indal 2026-12-21: readable night, no burned highlights.
# Camera never still (hermite keys + sway), word-events at WhisperX times (EV dict).
var cam: Camera3D
var t := 0.0
var frames := 0
var still_at := -1.0
var still_out := ""
var still_idx := 0
var still_times := [1.0, 4.0, 8.0, 12.0, 15.0, 19.0, 23.0, 27.0, 32.0, 36.0, 41.0, 45.0, 49.0, 51.0]
var still_list: Array = []
var range_from := -1
var range_to := -1
var range_frame := 0
const DUR := 51.82
# Word-event times (filled from WhisperX; estimates until then)
var EV := {
	"hook": 0.0, "tree": 1.46, "explode": 6.48, "date": 7.46, "plane": 10.36,
	"breakup": 11.97, "twobombs": 14.65, "x250": 16.49, "hiroshima": 18.37,
	"disaster": 19.31, "parachute": 20.89, "caught": 21.77, "soldiers": 22.85,
	"discover": 23.69, "tick": 26.99, "second": 28.81, "freefall": 30.27,
	"mud": 31.59, "buried": 33.05, "gov": 34.69, "years": 37.37, "document": 38.96,
	"secret": 39.34, "switch": 41.12, "locked": 43.16, "catastrophe": 44.58,
	"strongest": 46.98, "button": 48.60, "final_switch": 50.68,
}
var MAT := {}
var _cache := {}
var actors := {}
var tex := {}
var meta := {}
var bomb1: Node3D
var chute1: Node3D
var bomb2: Node3D
var plane: Node3D
var plane_wing: Node3D
var plane_tail: Node3D
var debris: Array = []
var search_cones: Array = []
var search_lights: Array = []
var smoke: Array = []
var puffs: Array = []
var stars: Array = []
var doc_paper: Node3D
var switch_lever: Node3D
var safe_plate_mat: StandardMaterial3D
var fire_light: OmniLight3D
var flash_light: OmniLight3D
var moon_light: DirectionalLight3D
var env_ref: Environment
var sky_mat: ProceduralSkyMaterial
var dissolve_quad: MeshInstance3D
var flag_cloth: Node3D
var cloud_small: Node3D
var cloud_big: Node3D
var fire_trail: Array = []
var city_group: Node3D
var city_suns: Array = []
var arm_mat: StandardMaterial3D
var flash_ball: MeshInstance3D
var dust_ring: MeshInstance3D
var nav_strobe: MeshInstance3D
var beacon: MeshInstance3D
var safe_glow: OmniLight3D
var sun_disc_mat: StandardMaterial3D
var strap1: MeshInstance3D
var strap2: MeshInstance3D
var firefly: MeshInstance3D
var sparks: Array = []
var pages: Array = []
var motes: Array = []
var wreck_ref: Node3D
var flash_cones: Array = []
var smoke_trail: Array = []
var day_dome_mat: ShaderMaterial
var engine_fire: Array = []
var tape_group: Node3D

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

func pbr(id: String, uv := Vector2.ONE, tint := Color.WHITE) -> StandardMaterial3D:
	var base := "res://assets/pbr/" + id
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(base + "_diff_2k.jpg")
	m.albedo_color = tint
	m.set("texture_repeat", 1)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.uv1_scale = Vector3(uv.x, uv.y, 1.0)
	m.normal_enabled = true
	m.normal_texture = load(base + "_nor_gl_2k.jpg")
	m.normal_scale = 0.7
	m.roughness = 1.0
	m.roughness_texture = load(base + "_rough_2k.jpg")
	m.ao_enabled = true
	m.ao_texture = load(base + "_ao_2k.jpg")
	m.ao_light_affect = 0.55
	m.heightmap_enabled = true
	m.heightmap_texture = load(base + "_ao_2k.jpg")
	m.heightmap_scale = 2.5
	return m

func tex_mat(path: String, rough := 0.55, metal := 0.35, uv := Vector2.ONE, tint := Color.WHITE, rough_path := "") -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if ResourceLoader.exists(path):
		m.albedo_texture = load(path)
	m.albedo_color = tint
	m.set("texture_repeat", 1)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.uv1_scale = Vector3(uv.x, uv.y, 1.0)
	m.roughness = rough
	m.metallic = metal
	if rough_path != "" and ResourceLoader.exists(rough_path):
		m.roughness_texture = load(rough_path)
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

func cone_mat(c: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, blend_add, depth_draw_never, cull_disabled;\nuniform vec4 tint : source_color;\nvoid fragment() { float ndv = abs(dot(normalize(NORMAL), normalize(VIEW))); float axial = sin(clamp(UV.y, 0.0, 1.0) * 3.14159); ALBEDO = tint.rgb; ALPHA = tint.a * pow(ndv, 1.6) * pow(max(axial, 0.0), 0.7); }"
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tint", c)
	return m

func box(parent: Node3D, pos: Vector3, size: Vector3, m: Material, rot := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	b.material = m
	mi.mesh = b
	if maxf(size.x, maxf(size.y, size.z)) < 0.7:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.rotation_degrees = rot
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func cyl(parent: Node3D, pos: Vector3, r: float, h: float, m: Material, rot := Vector3.ZERO, seg := 16, r_top := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = r if r_top < 0.0 else r_top
	cy.bottom_radius = r
	cy.height = h
	cy.radial_segments = seg
	cy.material = m
	mi.mesh = cy
	if r < 0.12:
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
	s.radial_segments = 18
	s.rings = 12
	s.material = m
	mi.mesh = s
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = dia
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

func beam(parent: Node3D, a: Vector3, b: Vector3, r: float, m: Material, seg := 7) -> MeshInstance3D:
	var d := b - a
	var len := d.length()
	var mi := cyl(parent, (a + b) * 0.5, r, len, m, Vector3.ZERO, seg)
	if len > 0.001:
		var q := Quaternion(Vector3.UP, d.normalized())
		mi.transform = Transform3D(Basis(q), (a + b) * 0.5)
	return mi

func tint_model(n: Node, tint: Color, rough_min := 0.0) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for si in range(mi.mesh.get_surface_count()):
			var m := mi.get_active_material(si)
			if m is StandardMaterial3D:
				var d := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
				d.albedo_color = d.albedo_color * tint
				if rough_min > 0.0:
					d.roughness = maxf(d.roughness, rough_min)
				mi.set_surface_override_material(si, d)
	for c in n.get_children():
		tint_model(c, tint, rough_min)

func load_model(parent: Node3D, path: String, pos: Vector3, rot_y := 0.0, scl := 1.0, tint := Color.WHITE, rough_min := 0.0) -> Node3D:
	var wrap := Node3D.new()
	wrap.position = pos
	wrap.rotation_degrees.y = rot_y
	wrap.scale = Vector3.ONE * scl
	parent.add_child(wrap)
	var ps: PackedScene = load("res://assets/models/" + path)
	if ps == null:
		push_warning("model missing: " + path)
		return wrap
	var inst := ps.instantiate()
	wrap.add_child(inst)
	if tint != Color.WHITE or rough_min > 0.0:
		tint_model(inst, tint, rough_min)
	return wrap

func load_mega(parent: Node3D, path: String, pos: Vector3, rot_y := 0.0, scl := 1.0) -> Node3D:
	# Megascans GLTF (CI ephemeral fetch, manifest-only in repo). Hide LOD1+
	# and extra variants that ship visible in the same scene.
	var wrap := Node3D.new()
	wrap.position = pos
	wrap.rotation_degrees.y = rot_y
	wrap.scale = Vector3.ONE * scl
	parent.add_child(wrap)
	var full := "res://assets/megascans/" + path
	if not ResourceLoader.exists(full):
		push_warning("megascans missing (fetch fallback): " + path)
		return wrap
	var ps: PackedScene = load(full)
	if ps == null:
		return wrap
	var inst := ps.instantiate()
	wrap.add_child(inst)
	var stack: Array = [inst]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		var nm := n.name
		if "_LOD1" in nm or "_LOD2" in nm or "_LOD3" in nm or "VarB" in nm or "VarC" in nm or "VarD" in nm:
			if n is Node3D:
				(n as Node3D).visible = false
		for c in n.get_children():
			stack.append(c)
	return wrap

var kit_cache := {}
func kit_piece(parent: Node3D, path: String, idx: int, pos: Vector3, rot_y := 0.0, scl := Vector3.ONE) -> Node3D:
	# One piece from a Megascans modular kit (pieces stacked at origin, facade +Z,
	# origin bottom-left). Duplicate wanted MeshInstance3D into a holder.
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees.y = rot_y
	holder.scale = scl
	parent.add_child(holder)
	var full := "res://assets/megascans/" + path
	if not ResourceLoader.exists(full):
		push_warning("kit missing (fetch fallback): " + path)
		return holder
	if not kit_cache.has(path):
		var ps: PackedScene = load(full)
		if ps == null:
			return holder
		var inst := ps.instantiate()
		var pieces: Array = []
		var stack: Array = [inst]
		while stack.size() > 0:
			var n: Node = stack.pop_back()
			if n is MeshInstance3D and not ("_LOD1" in n.name or "_LOD2" in n.name or "_LOD3" in n.name):
				pieces.append(n)
			for c in n.get_children():
				stack.append(c)
		pieces.reverse()
		kit_cache[path] = pieces
	var pieces2: Array = kit_cache[path]
	if idx < pieces2.size():
		holder.add_child((pieces2[idx] as Node).duplicate())
	return holder

func mega_building(parent: Node3D, pos: Vector3, rot_y: float, scl: float, variant: int) -> void:
	# Assembled Megascans modular building ~8m wide, facade +Z, depth to z=-5.
	var b := Node3D.new()
	b.position = pos
	b.rotation_degrees.y = rot_y
	b.scale = Vector3.ONE * scl
	parent.add_child(b)
	var gf := "modular_ground_floor/vb3hcbpdw_tier_3.gltf"
	var ff := "modular_first_floor/ulxqchsdw_tier_3.gltf"
	var rf := "modular_roof/vjrxedtdw_tier_3.gltf"
	var wl := "modular_wall/vjtadajdw_tier_3.gltf"
	if variant % 2 == 0:
		kit_piece(b, gf, 1, Vector3(-4, 0, 0))
		kit_piece(b, gf, 2, Vector3(0, 0, 0))
	else:
		kit_piece(b, gf, 0, Vector3(-4, 0, 0))
		kit_piece(b, gf, 3, Vector3(1, 0, 0))
		kit_piece(b, gf, 2, Vector3(1.5, 0, 0))
	for i in range(4):
		kit_piece(b, ff, (i + variant) % 2, Vector3(-4 + i * 2, 4, 0))
	# sides + back from wall kit
	kit_piece(b, wl, 3, Vector3(-4, 0, 0), -90.0, Vector3(1.43, 1.33, 1))
	kit_piece(b, wl, 4, Vector3(4, 0, -5), 90.0, Vector3(1.43, 1.33, 1))
	kit_piece(b, wl, 3, Vector3(4, 0, -5), 180.0, Vector3(2.3, 1.33, 1))
	kit_piece(b, wl, 4, Vector3(-4, 4, 0), -90.0, Vector3(1.43, 1.17, 1))
	kit_piece(b, wl, 3, Vector3(4, 4, -5), 90.0, Vector3(1.43, 1.17, 1))
	kit_piece(b, wl, 4, Vector3(4, 4, -5), 180.0, Vector3(2.3, 1.17, 1))
	# mansard roof squashed to ~2.5m
	tint_model(b, Color(0.92, 0.84, 0.72), 0.9)
	# FINAL ROUND: no European mansard — low kawara hip roof slabs + wide eaves (Japanese read)
	box(b, Vector3(-2.1, 8.05, -2.4), Vector3(5.4, 0.28, 6.2), MAT["tile_roof"], Vector3(0, 0, 13))
	box(b, Vector3(2.1, 8.05, -2.4), Vector3(5.4, 0.28, 6.2), MAT["tile_roof"], Vector3(0, 0, -13))
	box(b, Vector3(0, 8.62, -2.4), Vector3(0.5, 0.32, 6.3), MAT["planks_dark"])
	box(b, Vector3(0, 7.55, 0.55), Vector3(9.2, 0.16, 1.1), MAT["tile_roof"], Vector3(10, 0, 0), false)
	for lx in [-3.4, -1.2, 1.2, 3.4]:
		box(b, Vector3(lx, 2.1, 0.62), Vector3(0.16, 3.6, 0.10), MAT["planks_dark"], Vector3.ZERO, false)
		box(b, Vector3(lx, 5.9, 0.62), Vector3(0.16, 3.4, 0.10), MAT["planks_dark"], Vector3.ZERO, false)

func make_actor(parent: Node3D, key: String) -> void:
	var s := Sprite3D.new()
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.shaded = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.alpha_scissor_threshold = 0.5
	s.modulate = Color(0.82, 0.85, 0.92)
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	parent.add_child(s)
	var disc := cyl(parent, Vector3.ZERO, 0.44, 0.014, alpha_mat(Color(0.02, 0.03, 0.06, 0.55)), Vector3.ZERO, 26)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.scale = Vector3(1.3, 1, 0.72)
	actors[key] = {"s": s, "disc": disc, "cur": ""}

func place(key: String, pose: String, pos: Vector3, flip := false, bob := 0.0, pop := 1.0, vis := true, tilt := 0.0, darken := 1.0, hscale := 1.0) -> void:
	if not actors.has(key) or not tex.has(pose):
		return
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
	var feet_frac: float = m.get("feet_frac", 0.99)
	s.position = Vector3(pos.x, pos.y + (feet_frac - 0.5) * h + bob, pos.z)
	s.flip_h = flip
	var blink := 0.982 if fmod(t * 0.31 + pos.x * 0.37, 1.0) < 0.018 else 1.0
	s.scale = Vector3(1.0, blink, 1.0)
	s.rotation_degrees.z = tilt + sin(t * 1.35 + pos.x * 1.7) * 0.55
	s.modulate = Color(0.82 * darken, 0.85 * darken, 0.92 * darken)
	disc.position = Vector3(pos.x + 0.12, maxf(pos.y, 0.0) + 0.012, pos.z + 0.06)
	var ds: float = clampf(h / 1.7, 0.35, 1.5)
	disc.scale = Vector3(1.3 * ds, 1, 0.72 * ds)

func idle(time: float, ph: float) -> float:
	return sin(time * 1.8 + ph) * 0.008

func ease_out(u: float) -> float:
	return 1.0 - pow(1.0 - clampf(u, 0.0, 1.0), 3.0)

func clamp01(u: float) -> float:
	return clampf(u, 0.0, 1.0)

func bump(time: float, t0: float, width: float) -> float:
	var d := (time - t0) / width
	return exp(-d * d)

func seg_u(time: float, t0: float, t1: float) -> float:
	return ease_out(clamp01((time - t0) / maxf(t1 - t0, 0.01)))

func walk_pose(dist: float) -> String:
	# Palmer-style real walk: pose by distance/stride
	return "soldier_walk1" if int(dist / 0.38) % 2 == 0 else "soldier_walk2"

# ---------- builders ----------
func tree(parent: Node3D, pos: Vector3, h: float, seed: int, hero := false) -> void:
	var g := Node3D.new()
	g.position = pos
	parent.add_child(g)
	var bark: Material = MAT["bark"]
	cyl(g, Vector3(0, h * 0.32, 0), 0.30 if hero else 0.20, h * 0.68, bark, Vector3(2, 0, 3), 10, 0.16 if hero else 0.11)
	var branches := 7 if hero else 5
	for i in range(branches):
		var ang := hashf(seed, i) * TAU
		var y0 := h * (0.52 + hashf(seed, i + 9) * 0.30)
		var reach := h * (0.30 + hashf(seed, i + 20) * 0.22)
		var tip := Vector3(cos(ang) * reach, y0 + h * 0.20, sin(ang) * reach)
		beam(g, Vector3(0, y0, 0), tip, 0.055 if hero else 0.04, bark, 7)
		beam(g, tip, tip + Vector3(cos(ang + 0.6) * reach * 0.30, h * 0.10, sin(ang + 0.6) * reach * 0.30), 0.028, bark, 6)
	var blobs := 30 if hero else 16
	for i in range(blobs):
		var ang := hashf(seed + 3, i) * TAU
		var rr := h * (0.10 + hashf(seed + 4, i) * 0.30)
		var p := Vector3(cos(ang) * rr, h * (0.78 + hashf(seed + 5, i) * 0.34), sin(ang) * rr)
		var s := h * (0.19 + hashf(seed + 6, i) * 0.13)
		var leaf: Material = MAT["leaf"] if i % 3 != 0 else MAT["leaf2"]
		var b := sph(g, p, Vector3(s, s * 0.78, s), leaf, Vector3(0, hashf(seed, i) * 60.0, 0))
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func house(parent: Node3D, pos: Vector3, rot_y: float) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation_degrees.y = rot_y
	parent.add_child(g)
	box(g, Vector3(0, 1.55, 0), Vector3(6.4, 3.1, 4.6), MAT["house_wall"])
	box(g, Vector3(-1.75, 3.85, 0), Vector3(3.9, 0.22, 5.4), MAT["roof"], Vector3(0, 0, 33))
	box(g, Vector3(1.75, 3.85, 0), Vector3(3.9, 0.22, 5.4), MAT["roof"], Vector3(0, 0, -33))
	box(g, Vector3(2.2, 4.55, -0.9), Vector3(0.55, 1.5, 0.55), MAT["brick"])
	# porch
	box(g, Vector3(0, 0.18, 3.05), Vector3(5.6, 0.36, 1.7), MAT["planks"])
	box(g, Vector3(0, 2.62, 3.15), Vector3(5.8, 0.16, 1.9), MAT["roof"], Vector3(9, 0, 0))
	for sx in [-2.6, -0.9, 0.9, 2.6]:
		cyl(g, Vector3(sx, 1.35, 3.75), 0.07, 2.4, MAT["pole"], Vector3.ZERO, 8)
	box(g, Vector3(0.8, 1.15, 2.34), Vector3(0.95, 2.3, 0.1), MAT["door"])
	for wx in [-2.2, -0.9, 2.3]:
		box(g, Vector3(wx, 1.85, 2.34), Vector3(0.92, 1.15, 0.08), MAT["window_warm"], Vector3.ZERO, false)
		box(g, Vector3(wx, 1.85, 2.40), Vector3(1.02, 0.09, 0.05), MAT["trim"], Vector3.ZERO, false)
		box(g, Vector3(wx, 1.85, 2.40), Vector3(0.09, 1.25, 0.05), MAT["trim"], Vector3.ZERO, false)
	for wx in [-1.6, 1.6]:
		box(g, Vector3(3.24, 1.9, wx), Vector3(0.08, 1.05, 0.9), MAT["window_warm"], Vector3.ZERO, false)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.8, 2.3, 3.4)
	lamp.light_color = Color(1.0, 0.72, 0.42)
	lamp.light_energy = 0.55
	lamp.omni_range = 7.0
	g.add_child(lamp)
	sph(g, Vector3(0.8, 2.35, 3.35), Vector3(0.22, 0.22, 0.22), MAT["bulb"])

func barn(parent: Node3D, pos: Vector3, rot_y: float) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation_degrees.y = rot_y
	parent.add_child(g)
	box(g, Vector3(0, 1.9, 0), Vector3(7.0, 3.8, 5.0), MAT["barn_red"])
	box(g, Vector3(-1.95, 4.55, 0), Vector3(4.4, 0.22, 5.8), MAT["roof"], Vector3(0, 0, 36))
	box(g, Vector3(1.95, 4.55, 0), Vector3(4.4, 0.22, 5.8), MAT["roof"], Vector3(0, 0, -36))
	box(g, Vector3(0, 1.55, 2.54), Vector3(2.6, 3.1, 0.1), MAT["planks_dark"])
	box(g, Vector3(0, 1.55, 2.62), Vector3(3.4, 0.18, 0.06), MAT["trim"], Vector3(0, 0, 42), false)
	box(g, Vector3(0, 1.55, 2.62), Vector3(3.4, 0.18, 0.06), MAT["trim"], Vector3(0, 0, -42), false)
	box(g, Vector3(0, 3.55, 2.54), Vector3(1.1, 1.0, 0.08), MAT["window_dim"], Vector3.ZERO, false)
	# silo
	cyl(g, Vector3(5.2, 3.4, -0.6), 1.25, 6.8, MAT["silo"], Vector3.ZERO, 20)
	sph(g, Vector3(5.2, 6.85, -0.6), Vector3(2.55, 1.5, 2.55), MAT["silo_top"])

func truck(parent: Node3D, pos: Vector3, rot_y: float) -> Node3D:
	var g := Node3D.new()
	g.position = pos
	g.rotation_degrees.y = rot_y
	parent.add_child(g)
	box(g, Vector3(0, 0.95, 0), Vector3(4.6, 1.15, 1.9), MAT["olive"])
	box(g, Vector3(1.55, 1.72, 0), Vector3(1.5, 1.05, 1.85), MAT["olive"])
	box(g, Vector3(1.62, 1.85, 0), Vector3(1.15, 0.62, 1.7), MAT["glass"], Vector3.ZERO, false)
	box(g, Vector3(-1.15, 1.78, 0), Vector3(2.9, 0.75, 1.95), MAT["canvas_olive"])
	for wx in [-1.65, 1.65]:
		for wz in [-1.0, 1.0]:
			cyl(g, Vector3(wx, 0.48, wz), 0.48, 0.32, MAT["tire"], Vector3(90, 0, 0), 18)
			cyl(g, Vector3(wx, 0.48, wz * 1.02), 0.20, 0.34, MAT["hub"], Vector3(90, 0, 0), 12)
	for wz in [-0.62, 0.62]:
		sph(g, Vector3(2.34, 1.05, wz), Vector3(0.24, 0.24, 0.24), MAT["bulb"])
		var hl := SpotLight3D.new()
		hl.position = Vector3(2.4, 1.05, wz)
		hl.rotation_degrees = Vector3(0, 90, 0)
		hl.light_color = Color(1.0, 0.82, 0.55)
		hl.light_energy = 0.7
		hl.spot_range = 16.0
		hl.spot_angle = 24.0
		g.add_child(hl)
	return g

func make_bomb(parent: Node3D, scale_f := 1.0) -> Node3D:
	var g := Node3D.new()
	parent.add_child(g)
	var body := cyl(g, Vector3.ZERO, 0.42, 2.5, MAT["bomb_body"], Vector3(0, 0, 90), 22)
	body.scale = Vector3(1, 1, 1)
	sph(g, Vector3(1.28, 0, 0), Vector3(0.86, 0.84, 0.84), MAT["bomb_body"])
	sph(g, Vector3(-1.28, 0, 0), Vector3(0.7, 0.78, 0.78), MAT["bomb_body"])
	# bands + nose fuse
	cyl(g, Vector3(0.55, 0, 0), 0.445, 0.16, MAT["bomb_band"], Vector3(0, 0, 90), 22)
	cyl(g, Vector3(-0.45, 0, 0), 0.445, 0.16, MAT["bomb_band"], Vector3(0, 0, 90), 22)
	cyl(g, Vector3(1.78, 0, 0), 0.10, 0.34, MAT["steel"], Vector3(0, 0, 90), 12)
	# tail fins
	for a in [0.0, 90.0, 180.0, 270.0]:
		var fin := box(g, Vector3(-1.55, 0, 0), Vector3(0.85, 0.95, 0.07), MAT["bomb_fin"])
		fin.rotation_degrees.x = a
		fin.position = Vector3(-1.55, sin(deg_to_rad(a)) * 0.28, cos(deg_to_rad(a)) * 0.28)
	for sx in [-0.95, 0.05, 1.0]:
		cyl(g, Vector3(sx, 0, 0), 0.432, 0.035, MAT["steel"], Vector3(0, 0, 90), 26)
	# rivets
	for i in range(16):
		var ang := TAU * i / 16.0
		sph(g, Vector3(0.55, cos(ang) * 0.45, sin(ang) * 0.45), Vector3(0.07, 0.07, 0.07), MAT["steel"])
	g.scale = Vector3.ONE * scale_f
	return g

func make_chute(parent: Node3D) -> Node3D:
	var g := Node3D.new()
	parent.add_child(g)
	# domed canopy: stacked gore bands (cream / faded orange), vent at crown,
	# skirt band, seam cords, suspension lines converging to risers.
	var bands := [[1.92, 1.80, 0.0], [1.80, 1.48, 0.42], [1.48, 1.00, 0.84], [1.00, 0.42, 1.20]]
	for bi in range(bands.size()):
		var b: Array = bands[bi]
		var seg := cyl(g, Vector3(0, b[2] + 0.22, 0), b[0], 0.46, MAT["chute"] if bi % 2 == 0 else MAT["chute2"], Vector3.ZERO, 30, b[1])
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	cyl(g, Vector3(0, 1.50, 0), 0.42, 0.12, MAT["chute2"], Vector3.ZERO, 20, 0.30)
	cyl(g, Vector3(0, 1.58, 0), 0.17, 0.06, std(Color(0.16, 0.14, 0.12), 0.95), Vector3.ZERO, 16)
	cyl(g, Vector3(0, -0.04, 0), 1.94, 0.12, MAT["chute2"], Vector3.ZERO, 30, 1.90)
	for i in range(16):
		var ang := TAU * i / 16.0
		var ca := cos(ang)
		var sa := sin(ang)
		beam(g, Vector3(ca * 0.44, 1.44, sa * 0.44), Vector3(ca * 1.16, 1.02, sa * 1.16), 0.024, MAT["rope"], 5)
		beam(g, Vector3(ca * 1.16, 1.02, sa * 1.16), Vector3(ca * 1.90, 0.02, sa * 1.90), 0.024, MAT["rope"], 5)
		beam(g, Vector3(ca * 1.88, -0.06, sa * 1.88), Vector3(ca * 0.16, -1.72, sa * 0.16), 0.020, MAT["rope"], 5)
	# risers down to the bomb casing
	beam(g, Vector3(-0.16, -1.72, 0), Vector3(-0.30, -2.15, 0.08), 0.035, MAT["canvas_olive"], 6)
	beam(g, Vector3(0.16, -1.72, 0), Vector3(0.30, -2.15, -0.08), 0.035, MAT["canvas_olive"], 6)
	return g

func make_plane_procedural(parent: Node3D) -> Node3D:
	# B-52 procedural: long fuselage + hump, swept tapered wing w/ dihedral,
	# 8 engine pods in 4 pairs, tall fin. Nose +X. plane_wing/plane_tail stay
	# separate subnodes for the breakup.
	var g := Node3D.new()
	parent.add_child(g)
	cyl(g, Vector3(0.4, 0, 0), 0.62, 10.6, MAT["plane_body"], Vector3(0, 0, 90), 22)
	sph(g, Vector3(5.75, -0.02, 0), Vector3(1.55, 1.22, 1.22), MAT["plane_body"])
	cyl(g, Vector3(-5.55, 0.10, 0), 0.58, 1.9, MAT["plane_body"], Vector3(0, 0, 90), 18, 0.24)
	sph(g, Vector3(3.9, 0.42, 0), Vector3(3.4, 0.95, 1.10), MAT["plane_body"]) # dorsal hump
	box(g, Vector3(5.15, 0.38, 0), Vector3(1.35, 0.52, 0.92), MAT["glass"], Vector3(0, 0, -12), false) # cockpit glass
	for wx in [4.35, 3.85, 3.35]:
		for wz in [-0.60, 0.60]:
			sph(g, Vector3(wx, 0.28, wz), Vector3(0.20, 0.20, 0.08), MAT["window_dim"])
	# panel rings + cheatline + belly shading
	for px in [-3.6, -1.2, 1.4, 3.2, 4.7]:
		cyl(g, Vector3(px, 0, 0), 0.635, 0.045, MAT["plane_wing"], Vector3(0, 0, 90), 24)
	for wz in [-0.615, 0.615]:
		box(g, Vector3(0.6, 0.16, wz), Vector3(8.6, 0.13, 0.03), std(Color(0.30, 0.36, 0.46), 0.5, 0.4), Vector3.ZERO, false)
	box(g, Vector3(0.2, -0.58, 0), Vector3(7.6, 0.16, 0.85), std(Color(0.86, 0.87, 0.86), 0.55, 0.3), Vector3.ZERO, false)
	# wing (separate node): two swept tapered halves, slight dihedral
	plane_wing = Node3D.new()
	g.add_child(plane_wing)
	for side in [-1.0, 1.0]:
		var half := box(plane_wing, Vector3(-0.55, -0.18, side * 3.35), Vector3(2.35, 0.17, 6.9), MAT["plane_wing"], Vector3(side * -4.5, side * 17.0, 0))
		half.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		box(plane_wing, Vector3(-2.05, 0.28, side * 6.55), Vector3(1.15, 0.13, 1.5), MAT["plane_wing"], Vector3(side * -4.5, side * 17.0, 0))
	# 8 engine pods in 4 paired nacelles under the swept wing
	for pz in [-4.55, -2.35, 2.35, 4.55]:
		var px2 := 0.95 - absf(pz) * 0.30
		var py := -0.62 + absf(pz) * 0.055
		for off in [-0.34, 0.34]:
			cyl(plane_wing, Vector3(px2, py, pz + off), 0.32, 2.0, MAT["plane_body"], Vector3(0, 0, 90), 14)
			cyl(plane_wing, Vector3(px2 + 0.94, py, pz + off), 0.225, 0.07, std(Color(0.05, 0.05, 0.06), 0.9), Vector3(0, 0, 90), 14)
			cyl(plane_wing, Vector3(px2 - 0.94, py, pz + off), 0.19, 0.07, MAT["steel"], Vector3(0, 0, 90), 12)
		beam(plane_wing, Vector3(px2 - 0.2, py + 0.24, pz), Vector3(px2 - 0.55, -0.12, pz), 0.09, MAT["plane_wing"], 7)
	# tail (separate node): tall swept fin + swept stabilizers
	plane_tail = Node3D.new()
	g.add_child(plane_tail)
	box(plane_tail, Vector3(-5.85, 1.35, 0), Vector3(1.85, 2.85, 0.20), MAT["plane_wing"], Vector3(0, 0, 17))
	box(plane_tail, Vector3(-6.15, 2.62, 0), Vector3(1.05, 0.55, 0.22), MAT["plane_body"], Vector3(0, 0, 17))
	for side2 in [-1.0, 1.0]:
		box(plane_tail, Vector3(-6.05, 0.28, side2 * 1.55), Vector3(1.35, 0.15, 3.3), MAT["plane_wing"], Vector3(side2 * -3.0, side2 * 15.0, 0))
	for side3 in [-1.0, 1.0]:
		box(plane_wing, Vector3(0.62, -0.10, side3 * 3.35), Vector3(0.30, 0.20, 6.9), MAT["steel"], Vector3(side3 * -4.5, side3 * 17.0, 0), false)
	box(g, Vector3(0.4, 0.60, 0), Vector3(9.2, 0.10, 0.55), std(Color(0.80, 0.84, 0.88), 0.35, 0.4), Vector3.ZERO, false)
	# nav lights / beacon / strobe
	sph(g, Vector3(-2.0, 0.30, 7.05), Vector3(0.24, 0.24, 0.24), MAT["nav_red"])
	sph(g, Vector3(-2.0, 0.30, -7.05), Vector3(0.24, 0.24, 0.24), MAT["nav_green"])
	sph(g, Vector3(-6.45, 0.30, 0), Vector3(0.20, 0.20, 0.20), MAT["bulb"])
	beacon = sph(g, Vector3(1.2, 0.78, 0), Vector3(0.20, 0.20, 0.20), MAT["nav_red"])
	nav_strobe = sph(g, Vector3(-6.5, 2.75, 0), Vector3(0.26, 0.26, 0.26), MAT["bulb"])
	return g

func make_plane(parent: Node3D) -> Node3D:
	# HY3D B-52 (image-to-3D from our reference, indal site 2026-12-22):
	# nose +Z, wingspan X~1.02, length Z~1.19, height Y~0.35. Rotate to nose +X,
	# stretch wingspan. Single mesh: breakup sold by tumble + debris/fire/smoke.
	if ResourceLoader.exists("res://assets/models/hy3d/hy3d_b52.glb"):
		var ps: PackedScene = load("res://assets/models/hy3d/hy3d_b52.glb")
		if ps != null:
			var g := Node3D.new()
			parent.add_child(g)
			var holder := Node3D.new()
			holder.rotation_degrees.y = 90.0
			g.add_child(holder)
			var inst := ps.instantiate()
			inst.scale = Vector3(16.5, 12.0, 13.0)
			inst.position = Vector3(0, -2.1, 0)
			holder.add_child(inst)
			tint_model(inst, Color(1.04, 1.06, 1.10), 0.55)
			plane_wing = Node3D.new()
			g.add_child(plane_wing)
			plane_tail = Node3D.new()
			g.add_child(plane_tail)
			# nav lights / beacon / strobe at wingtips + tail (nose +X)
			sph(g, Vector3(-2.6, 0.1, 8.2), Vector3(0.24, 0.24, 0.24), MAT["nav_red"])
			sph(g, Vector3(-2.6, 0.1, -8.2), Vector3(0.24, 0.24, 0.24), MAT["nav_green"])
			beacon = sph(g, Vector3(1.0, 1.15, 0), Vector3(0.20, 0.20, 0.20), MAT["nav_red"])
			nav_strobe = sph(g, Vector3(-7.6, 2.1, 0), Vector3(0.26, 0.26, 0.26), MAT["bulb"])
			return g
	return make_plane_procedural(parent)

func police_tape(parent: Node3D) -> Node3D:
	# Literal in-world barrier at «الحكومة مانعة» — yellow/black striped tape
	# on posts around crater, no readable text. Sagging segments, two heights.
	var g := Node3D.new()
	parent.add_child(g)
	var yellow := std(Color(0.95, 0.78, 0.10), 0.6)
	var black := std(Color(0.08, 0.08, 0.09), 0.6)
	var post_m := std(Color(0.25, 0.26, 0.28), 0.5, 0.6)
	var runs: Array = [
		[Vector3(12.6, 0, 3.1), Vector3(21.4, 0, 3.1)],
		[Vector3(12.6, 0, 3.1), Vector3(12.6, 0, -4.9)],
		[Vector3(21.4, 0, 3.1), Vector3(21.4, 0, -4.9)],
		[Vector3(12.6, 0, -4.9), Vector3(21.4, 0, -4.9)],
	]
	for run in runs:
		var a: Vector3 = run[0]
		var b: Vector3 = run[1]
		var length := a.distance_to(b)
		var posts := int(length / 2.2) + 1
		for i in range(posts + 1):
			var pp: Vector3 = a.lerp(b, float(i) / float(posts))
			cyl(g, pp + Vector3(0, 0.55, 0), 0.045, 1.1, post_m, Vector3.ZERO, 8)
			sph(g, pp + Vector3(0, 1.12, 0), Vector3(0.13, 0.13, 0.13), yellow)
		for hgt in [1.02, 0.62]:
			var segs := int(length / 0.42)
			for i in range(segs):
				var u0 := float(i) / float(segs)
				var u1 := float(i + 1) / float(segs)
				var sag0 := sin(u0 * PI * float(posts)) * 0.07
				var sag1 := sin(u1 * PI * float(posts)) * 0.07
				var p0: Vector3 = a.lerp(b, u0) + Vector3(0, hgt - sag0, 0)
				var p1: Vector3 = a.lerp(b, u1) + Vector3(0, hgt - sag1, 0)
				var mid: Vector3 = (p0 + p1) * 0.5
				var seg := box(g, mid, Vector3(p0.distance_to(p1) + 0.02, 0.10, 0.02), yellow if i % 2 == 0 else black, Vector3.ZERO, false)
				seg.look_at_from_position(mid, p1, Vector3.UP)
				seg.rotate_object_local(Vector3.UP, PI * 0.5)
	g.visible = false
	return g

func searchlight(parent: Node3D, pos: Vector3, target: Vector3) -> void:
	var g := Node3D.new()
	g.position = pos
	parent.add_child(g)
	box(g, Vector3(0, 0.35, 0), Vector3(0.9, 0.7, 0.9), MAT["olive"])
	cyl(g, Vector3(0, 0.95, 0), 0.42, 0.55, MAT["steel"], Vector3(55, 0, 0), 18, 0.34)
	sph(g, Vector3(0, 1.12, 0.22), Vector3(0.40, 0.40, 0.22), MAT["bulb"])
	var cone := cyl(parent, Vector3.ZERO, 0.30, 11.0, cone_mat(Color(1.0, 0.92, 0.70, 0.065)), Vector3.ZERO, 24, 1.45)
	(cone.mesh as CylinderMesh).cap_top = false
	(cone.mesh as CylinderMesh).cap_bottom = false
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mid := (target + pos) * 0.5 + Vector3(0, 0.55, 0)
	var d := (target - pos).normalized()
	cone.transform = Transform3D(Basis(Quaternion(Vector3.UP, d)), mid)
	search_cones.append([cone, pos, target])
	var sp := SpotLight3D.new()
	sp.position = pos + Vector3(0, 1.1, 0)
	sp.light_color = Color(1.0, 0.90, 0.70)
	sp.light_energy = 1.15
	sp.spot_range = 26.0
	sp.spot_angle = 17.0
	parent.add_child(sp)
	sp.look_at(target, Vector3.UP)
	search_lights.append([sp, pos, target])

func fence_run(parent: Node3D, a: Vector3, b: Vector3) -> void:
	var n := int(a.distance_to(b) / 1.7)
	for i in range(n + 1):
		var p := a.lerp(b, float(i) / maxf(float(n), 1.0))
		box(parent, p + Vector3(0, 0.55, 0), Vector3(0.13, 1.1, 0.13), MAT["pole"], Vector3(0, hashf(i, 3) * 8.0, hashf(i, 4) * 4.0 - 2.0))
	for hy in [0.45, 0.85]:
		beam(parent, a + Vector3(0, hy, 0), b + Vector3(0, hy, 0), 0.045, MAT["planks_dark"], 6)

func crate(parent: Node3D, pos: Vector3, s: float, rot_y: float) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation_degrees.y = rot_y
	parent.add_child(g)
	box(g, Vector3(0, s * 0.5, 0), Vector3(s, s, s), MAT["planks"])
	box(g, Vector3(0, s * 0.5, s * 0.51), Vector3(s * 1.25, s * 0.16, 0.05), MAT["planks_dark"], Vector3(0, 0, 42), false)
	box(g, Vector3(0, s * 0.5, s * 0.51), Vector3(s * 1.25, s * 0.16, 0.05), MAT["planks_dark"], Vector3(0, 0, -42), false)

func jp_house(parent: Node3D, pos: Vector3, w: float, h: float, rot_y: float, wall: Material) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation_degrees.y = rot_y
	parent.add_child(g)
	box(g, Vector3(0, h * 0.5, 0), Vector3(w, h, w * 0.85), wall)
	box(g, Vector3(-w * 0.28, h + w * 0.16, 0), Vector3(w * 0.72, 0.14, w * 1.02), MAT["tile_roof"], Vector3(0, 0, 30))
	box(g, Vector3(w * 0.28, h + w * 0.16, 0), Vector3(w * 0.72, 0.14, w * 1.02), MAT["tile_roof"], Vector3(0, 0, -30))
	box(g, Vector3(0, 0.14, 0), Vector3(w + 0.16, 0.28, w * 0.92), MAT["stone"], Vector3.ZERO, false)
	box(g, Vector3(0, h + w * 0.30, 0), Vector3(0.16, 0.14, w * 1.04), MAT["planks_dark"], Vector3.ZERO, false)
	box(g, Vector3(0, h * 0.80, w * 0.47), Vector3(w * 0.92, 0.07, 0.34), MAT["tile_roof"], Vector3(18, 0, 0), false)
	box(g, Vector3(0, h * 0.42, w * 0.44), Vector3(w * 0.34, h * 0.62, 0.06), MAT["door"], Vector3.ZERO, false)
	for wx in [-w * 0.30, w * 0.30]:
		box(g, Vector3(wx, h * 0.62, w * 0.44), Vector3(w * 0.26, h * 0.34, 0.05), MAT["window_warm"], Vector3.ZERO, false)
		box(g, Vector3(wx - w * 0.20, h * 0.62, w * 0.45), Vector3(w * 0.11, h * 0.38, 0.04), MAT["planks_dark"], Vector3.ZERO, false)
		box(g, Vector3(wx + w * 0.20, h * 0.62, w * 0.45), Vector3(w * 0.11, h * 0.38, 0.04), MAT["planks_dark"], Vector3.ZERO, false)
		box(g, Vector3(wx, h * 0.30, w * 0.445), Vector3(w * 0.20, h * 0.30, 0.02), alpha_mat(Color(0.16, 0.14, 0.11, 0.34)), Vector3.ZERO, false)
	beam(g, Vector3(-w * 0.52, h + w * 0.05, w * 0.52), Vector3(w * 0.52, h + w * 0.05, w * 0.52), 0.035, MAT["steel"], 7)
	cyl(g, Vector3(w * 0.50, h * 0.5, w * 0.52), 0.035, h, MAT["steel"], Vector3.ZERO, 7)

func mushroom(parent: Node3D, pos: Vector3, scale_f: float, mat: Material) -> Node3D:
	# layered soft-alpha stem + rolling cap (director: smoke, not a lollipop)
	var g := Node3D.new()
	g.position = pos
	parent.add_child(g)
	cyl(g, Vector3(0, 1.55, 0), 0.52, 3.1, mat, Vector3.ZERO, 16, 0.92)
	cyl(g, Vector3(0.18, 1.2, 0.1), 0.36, 2.4, mat, Vector3(3, 0, -4), 12, 0.62)
	cyl(g, Vector3(-0.2, 1.35, -0.08), 0.32, 2.7, mat, Vector3(-3, 0, 4), 12, 0.58)
	# dust skirt at base
	var skirt := sph(g, Vector3(0, 0.28, 0), Vector3(3.1, 0.75, 3.1), mat)
	skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# cap: flattened rolling lobes + bright core + under-disc
	sph(g, Vector3(0, 3.55, 0), Vector3(3.9, 1.75, 3.9), mat)
	sph(g, Vector3(-1.35, 3.22, 0.35), Vector3(2.3, 1.35, 2.3), mat)
	sph(g, Vector3(1.4, 3.28, -0.3), Vector3(2.4, 1.4, 2.4), mat)
	sph(g, Vector3(0.3, 3.15, 1.25), Vector3(2.1, 1.2, 2.1), mat)
	sph(g, Vector3(-0.35, 3.2, -1.2), Vector3(2.0, 1.15, 2.0), mat)
	sph(g, Vector3(0, 4.30, 0), Vector3(2.55, 1.5, 2.55), mat)
	sph(g, Vector3(0.55, 4.05, 0.4), Vector3(1.7, 1.1, 1.7), mat)
	var dark := alpha_mat(Color(0.22, 0.20, 0.20, 0.55))
	for di in range(9):
		var da := TAU * di / 9.0
		sph(g, Vector3(cos(da) * 1.55, 3.35 + (di % 3) * 0.38, sin(da) * 1.55), Vector3(1.15, 0.85, 1.15), dark)
		sph(g, Vector3(cos(da + 0.4) * 0.55, 1.1 + (di % 4) * 0.55, sin(da + 0.4) * 0.55), Vector3(0.75, 1.0, 0.75), dark)
	var under := cyl(g, Vector3(0, 3.02, 0), 1.75, 0.34, mat, Vector3.ZERO, 20, 1.95)
	under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.scale = Vector3.ONE * scale_f
	return g

func build_city(parent: Node3D) -> void:
	city_group = Node3D.new()
	city_group.position = Vector3(-31, 0, -13)
	city_group.rotation_degrees.y = 18
	parent.add_child(city_group)
	box(city_group, Vector3(0, 0.01, -3.0), Vector3(42, 0.04, 40), pbr("aerial_sand", Vector2(18, 14), Color(0.52, 0.46, 0.34)), Vector3.ZERO, false)
	# river with bridge in front of city
	var river := box(city_group, Vector3(0, 0.04, 5.2), Vector3(30, 0.08, 3.6), MAT["river"], Vector3.ZERO, false)
	river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box(city_group, Vector3(0, 0.10, 3.25), Vector3(30, 0.18, 0.5), MAT["stone"], Vector3.ZERO, false)
	box(city_group, Vector3(0, 0.10, 7.15), Vector3(30, 0.18, 0.5), MAT["stone"], Vector3.ZERO, false)
	box(city_group, Vector3(2.5, 0.42, 5.2), Vector3(1.9, 0.22, 4.6), MAT["planks"])
	for rz in [3.4, 5.2, 7.0]:
		box(city_group, Vector3(1.62, 0.85, rz), Vector3(0.09, 0.7, 0.09), MAT["pole"])
		box(city_group, Vector3(3.38, 0.85, rz), Vector3(0.09, 0.7, 0.09), MAT["pole"])
	beam(city_group, Vector3(1.62, 1.18, 3.2), Vector3(1.62, 1.18, 7.2), 0.04, MAT["pole"], 6)
	beam(city_group, Vector3(3.38, 1.18, 3.2), Vector3(3.38, 1.18, 7.2), 0.04, MAT["pole"], 6)
	# streets
	box(city_group, Vector3(0, 0.03, 1.6), Vector3(28, 0.06, 1.7), MAT["city_street"], Vector3.ZERO, false)
	box(city_group, Vector3(-3.5, 0.03, -2.5), Vector3(1.7, 0.06, 11), MAT["city_street"], Vector3.ZERO, false)
	box(city_group, Vector3(4.5, 0.03, -2.5), Vector3(1.7, 0.06, 11), MAT["city_street"], Vector3.ZERO, false)
	# wooden houses rows
	var walls: Array = [MAT["house_wall"], MAT["planks"], MAT["canvas_wall"]]
	for i in range(66):
		var row := i / 11
		var col := i % 11
		var hx := -12.5 + col * 2.5 + hashf(i, 111) * 0.5
		var hz := -0.4 - row * 2.6 + hashf(i, 112) * 0.4
		if absf(hx + 3.5) < 1.4 or absf(hx - 4.5) < 1.4:
			continue
		if row < 2 and i % 2 == 0:
			continue # round4 mega hero row owns the front
		if row >= 3 and i % 3 == 0:
			# real model houses in the back rows, varied scale/turn, muted warm tint
			load_model(city_group, "quaternius_house/quaternius_house.glb", Vector3(hx, 0, hz), hashf(i, 116) * 24.0 - 12.0, 0.52 + hashf(i, 117) * 0.30, Color(0.74, 0.66, 0.58), 0.9)
		else:
			jp_house(city_group, Vector3(hx, 0, hz), 1.75 + hashf(i, 113) * 0.55, 1.45 + hashf(i, 114) * 1.15, hashf(i, 115) * 10.0 - 5.0, walls[i % 3])
	# ROUND4: assembled Megascans modular buildings — hero row near street
	# HY3D Japanese houses (image-to-3D, kawara roof + lattice) — hero front row
	if ResourceLoader.exists("res://assets/models/hy3d/hy3d_house.glb"):
		load_model(city_group, "hy3d/hy3d_house.glb", Vector3(-10.5, 0, -0.3), 8.0, 7.0, Color(0.96, 0.90, 0.82), 0.9)
		load_model(city_group, "hy3d/hy3d_house.glb", Vector3(-5.6, 0, -0.7), -5.0, 7.8, Color(0.90, 0.84, 0.78), 0.9)
		load_model(city_group, "hy3d/hy3d_house.glb", Vector3(0.6, 0, -0.4), 3.0, 7.4, Color(1.0, 0.94, 0.86), 0.9)
		load_model(city_group, "hy3d/hy3d_house.glb", Vector3(6.4, 0, -0.8), -7.0, 8.0, Color(0.88, 0.82, 0.76), 0.9)
		load_model(city_group, "hy3d/hy3d_house.glb", Vector3(11.8, 0, -0.3), 10.0, 6.8, Color(0.94, 0.88, 0.80), 0.9)
	else:
		mega_building(city_group, Vector3(-7.5, 0, -1.2), 4.0, 0.62, 0)
		mega_building(city_group, Vector3(1.8, 0, -1.6), -3.0, 0.58, 1)
		mega_building(city_group, Vector3(9.5, 0, -2.0), 6.0, 0.66, 2)
	mega_building(city_group, Vector3(-11.5, 0, -6.5), 10.0, 0.72, 3)
	mega_building(city_group, Vector3(6.0, 0, -7.0), -6.0, 0.78, 4)
	mega_building(city_group, Vector3(-2.0, 0, -8.5), 2.0, 0.85, 5)
	# taller city blocks behind the wooden houses (dense skyline, lit windows)
	for i in range(30):
		var bx := -14.0 + (i % 10) * 3.1 + hashf(i, 121) * 0.8
		var bz := -13.5 - (i / 10) * 3.4
		var bh := 3.2 + hashf(i, 122) * 3.6
		if i % 4 == 1:
			load_model(city_group, "quaternius_town_house/quaternius_town_house.glb", Vector3(bx, 0, bz), hashf(i, 124) * 16.0 - 8.0, 0.42 + hashf(i, 125) * 0.22, Color(0.70, 0.66, 0.62), 0.9)
			continue
		box(city_group, Vector3(bx, bh * 0.5, bz), Vector3(2.2 + hashf(i, 123), bh, 2.0), MAT["stone"] if i % 3 else MAT["canvas_wall"])
		box(city_group, Vector3(bx, bh + 0.14, bz), Vector3(2.45 + hashf(i, 123), 0.28, 2.25), MAT["tile_roof"], Vector3.ZERO, false)
		if i % 3 == 0:
			cyl(city_group, Vector3(bx + 0.6, bh + 0.75, bz - 0.4), 0.42, 0.95, MAT["planks_dark"], Vector3.ZERO, 12)
		for wy in range(int(bh / 0.9)):
			for wx in [-0.55, 0.05, 0.65]:
				if hashf(i * 7 + wy, int(wx * 10.0) + 40) > 0.45:
					box(city_group, Vector3(bx + wx, 0.7 + wy * 0.9, bz + 1.03), Vector3(0.34, 0.46, 0.05), MAT["window_warm"], Vector3.ZERO, false)
	# dome building silhouette (exhibition hall-like) by the river
	var dome := Node3D.new()
	dome.position = Vector3(-3.4, 0, 1.6)
	dome.scale = Vector3.ONE * 1.6
	city_group.add_child(dome)
	box(dome, Vector3(0, 1.15, 0), Vector3(3.4, 2.3, 2.6), MAT["stone"])
	for wx in [-1.15, -0.4, 0.4, 1.15]:
		box(dome, Vector3(wx, 1.25, 1.33), Vector3(0.5, 1.5, 0.06), MAT["window_dim"], Vector3.ZERO, false)
	cyl(dome, Vector3(0, 2.55, 0), 1.05, 0.55, MAT["stone"], Vector3.ZERO, 18)
	sph(dome, Vector3(0, 3.25, 0), Vector3(2.25, 1.65, 2.25), MAT["dome_top"])
	cyl(dome, Vector3(0, 4.25, 0), 0.09, 0.65, MAT["steel"], Vector3.ZERO, 8)
	# ribbed dome: meridian ribs + two stone rings (Genbaku silhouette)
	for ri in range(10):
		var ra := TAU * ri / 10.0
		var prev := Vector3(cos(ra) * 1.10, 2.82, sin(ra) * 1.10)
		for step in range(1, 5):
			var ph := float(step) / 4.0 * PI * 0.5
			var pt := Vector3(cos(ra) * cos(ph) * 1.13, 2.82 + sin(ph) * 0.86, sin(ra) * cos(ph) * 1.13)
			beam(dome, prev, pt, 0.045, MAT["stone"], 6)
			prev = pt
	cyl(dome, Vector3(0, 2.86, 0), 1.14, 0.10, MAT["stone"], Vector3.ZERO, 24, 1.10)
	cyl(dome, Vector3(0, 3.38, 0), 0.82, 0.08, MAT["stone"], Vector3.ZERO, 24, 0.74)
	for cx3 in [-1.45, -0.75, 0.75, 1.45]:
		cyl(dome, Vector3(cx3, 1.15, 1.42), 0.11, 2.3, MAT["stone"], Vector3.ZERO, 10)
	box(dome, Vector3(0, 0.10, 1.85), Vector3(3.9, 0.20, 0.9), MAT["stone"])
	box(dome, Vector3(0, 0.26, 1.62), Vector3(3.5, 0.16, 0.6), MAT["stone"])
	# pagoda-ish tower + utility poles + lanterns along street
	load_model(city_group, "quaternius_temple_a/quaternius_temple_a.glb", Vector3(8.8, 0, -3.2), -14.0, 1.18, Color(0.80, 0.72, 0.66), 0.9)
	load_model(city_group, "quaternius_temple_c/quaternius_temple_c.glb", Vector3(-9.8, 0, -5.6), 20.0, 0.82, Color(0.80, 0.72, 0.66), 0.9)
	var pag := Node3D.new()
	pag.position = Vector3(11.6, 0, -6.4)
	pag.scale = Vector3.ONE * 0.8
	city_group.add_child(pag)
	for lvl in range(4):
		var wdt := 2.3 - lvl * 0.42
		box(pag, Vector3(0, 0.65 + lvl * 1.18, 0), Vector3(wdt, 1.15, wdt), MAT["planks_dark"])
		box(pag, Vector3(0, 1.32 + lvl * 1.18, 0), Vector3(wdt + 0.85, 0.16, wdt + 0.85), MAT["tile_roof"], Vector3(0, 45, 0))
	cyl(pag, Vector3(0, 5.35, 0), 0.06, 0.9, MAT["steel"], Vector3.ZERO, 8)
	for i in range(6):
		var px := -11.0 + i * 4.4
		cyl(city_group, Vector3(px, 1.9, 2.65), 0.06, 3.8, MAT["pole"], Vector3.ZERO, 8)
		box(city_group, Vector3(px, 3.55, 2.65), Vector3(1.15, 0.09, 0.09), MAT["pole"])
		sph(city_group, Vector3(px + 1.4, 1.55, 2.45), Vector3(0.34, 0.42, 0.34), MAT["lantern_warm"])
		cyl(city_group, Vector3(px + 1.4, 0.7, 2.45), 0.045, 1.4, MAT["pole"], Vector3.ZERO, 7)
	# scale clouds: small (1945) then giant silhouette behind city (250x)
	# DAYLIGHT comparison insert (Japan 1945) — visually distinct from 1961 NC night field:
	# warm sun wash over city only, pale hills backdrop, cherry trees, torii gate by river.
	for lx in [-9.0, 0.0, 9.0]:
		var sun := OmniLight3D.new()
		sun.position = Vector3(lx, 13.0, 6.0)
		sun.light_color = Color(1.0, 0.88, 0.68)
		sun.light_energy = 0.22
		sun.omni_range = 30.0
		sun.omni_attenuation = 0.55
		city_group.add_child(sun)
		city_suns.append(sun)
	sun_disc_mat = emissive(Color(1.0, 0.86, 0.58), 0.12)
	var sun_glow := sph(city_group, Vector3(7.5, 15.5, -24.0), Vector3(7.5, 7.5, 1.0), alpha_mat(Color(1.0, 0.82, 0.52, 0.20)))
	sun_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in range(7):
		var hx2 := -18.0 + i * 6.0
		sph(city_group, Vector3(hx2, 1.2, -21.0 - hashf(i, 131) * 3.0), Vector3(11.0, 5.5 + hashf(i, 132) * 2.5, 5.0), std(Color(0.36, 0.48, 0.40), 0.98))
	for i in range(9):
		var cx2 := -12.0 + i * 3.1
		cyl(city_group, Vector3(cx2, 1.1, 2.9), 0.09, 2.2, MAT["bark"], Vector3(0, 0, 4), 8)
		beam(city_group, Vector3(cx2, 1.9, 2.9), Vector3(cx2 - 0.7, 2.9, 2.75), 0.05, MAT["bark"], 6)
		beam(city_group, Vector3(cx2, 2.0, 2.9), Vector3(cx2 + 0.75, 3.05, 3.05), 0.05, MAT["bark"], 6)
		for ci in range(26):
			var co := Vector3((hashf(i * 16 + ci, 141) - 0.5) * 1.9, 2.45 + hashf(i * 16 + ci, 142) * 1.05, 2.9 + (hashf(i * 16 + ci, 143) - 0.5) * 1.1)
			var cs := 0.13 + hashf(i * 26 + ci, 144) * 0.17
			sph(city_group, Vector3(cx2, 0, 0) + co, Vector3(cs * 1.3, cs * 0.8, cs * 1.3), std(Color(0.78, 0.64, 0.64) if ci % 3 else Color(0.62, 0.58, 0.52), 0.97))
	# torii gate on river bank
	var torii := Node3D.new()
	torii.position = Vector3(0.6, 0, 3.1)
	city_group.add_child(torii)
	for tx in [-0.85, 0.85]:
		cyl(torii, Vector3(tx, 1.45, 0), 0.13, 2.9, MAT["red_stamp"], Vector3.ZERO, 10)
	box(torii, Vector3(0, 3.05, 0), Vector3(2.9, 0.24, 0.30), MAT["red_stamp"], Vector3(0, 0, 2))
	box(torii, Vector3(0, 2.45, 0), Vector3(2.3, 0.18, 0.24), MAT["red_stamp"])
	# Megascans photogrammetry: Japanese street curbs + brick rubble (city depth)
	for ci2 in range(4):
		load_mega(city_group, "jp_street_curb/SM_zdklfagrx_tier_3.gltf", Vector3(-8.2 + ci2 * 5.5, 0.02, 2.75), 0.0, 1.35)
	load_mega(city_group, "bricks_rubble/rjgse_tier_3.gltf", Vector3(-5.6, 0.05, 3.3), 35.0, 2.4)
	load_mega(city_group, "concrete_rubble_pile/tgdtfg0da_tier_3.gltf", Vector3(6.8, 0.0, 3.6), -20.0, 0.8)
	for i in range(7):
		jp_house(city_group, Vector3(-13.5 + i * 4.4, 0, 10.6 + hashf(i, 151) * 1.2), 2.5, 1.9, hashf(i, 152) * 14.0 - 7.0, walls[i % 3])
	for i in range(12):
		var fx := -20.0 + i * 3.8
		var fh := 5.0 + hashf(i, 301) * 5.5
		box(city_group, Vector3(fx, fh * 0.5, -19.5 - hashf(i, 302) * 3.0), Vector3(3.0, fh, 2.6), std(Color(0.55, 0.58, 0.62), 0.98), Vector3.ZERO, false)
	cloud_small = mushroom(city_group, Vector3(3.2, 0.4, -7.0), 0.55, MAT["cloud_smoke"])
	cloud_big = mushroom(city_group, Vector3(4.2, 0.2, -10.5), 0.2, MAT["cloud_big"])
	cloud_small.visible = false
	cloud_big.visible = false


func _ready() -> void:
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
	if FileAccess.file_exists("res://assets/chars/meta.json"):
		meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/chars/meta.json"))
	# ALWAYS merge soldier poses, whatever meta.json contains. CI run 50882354551
	# proved meta.json at runtime can be the OLD Palmer meta (workflow cache
	# restores project/assets over checkout): non-empty, so the old is_empty()
	# fallback never fired and soldier keys never entered tex. Baked-in poses
	# are authoritative for this short; meta.json only supplements.
	for k in ["soldier_stand","soldier_shocked","soldier_point_up","soldier_walk1","soldier_walk2","soldier_back"]:
		if not meta.has(k):
			meta[k] = {"h": 1.72, "feet_frac": 0.9938}
	if not meta.has("soldier_kneel_inspect"):
		meta["soldier_kneel_inspect"] = {"h": 1.25, "feet_frac": 0.9938}
	if true:
		# Character texture loading, triple path. CI plates (rounds 3-5) lost ALL
		# soldiers while local stills showed them; discs/flashlights rendered, so
		# place() ran but sprites drew nothing. Path 1 bypasses fetch/import/cache
		# entirely: decode the repo b64 sprite in GDScript. Path 2 is the Palmer
		# CI-proven imported-resource load. Path 3 is the raw PNG file.
		for k in meta.keys():
			var loaded := ""
			var b64_path := ProjectSettings.globalize_path("res://../sprites/chars/" + k + ".png.b64")
			if FileAccess.file_exists(b64_path):
				var raw := Marshalls.base64_to_raw(FileAccess.get_file_as_string(b64_path).strip_edges())
				var img := Image.new()
				if raw.size() > 1000 and img.load_png_from_buffer(raw) == OK:
					img.generate_mipmaps()
					tex[k] = ImageTexture.create_from_image(img)
					loaded = "b64"
			if not tex.has(k):
				var res_tex: Texture2D = load("res://assets/chars/" + k + ".png")
				if res_tex:
					tex[k] = res_tex
					loaded = "import"
			if not tex.has(k):
				var img2 := Image.load_from_file(ProjectSettings.globalize_path("res://assets/chars/" + k + ".png"))
				if img2:
					img2.generate_mipmaps()
					tex[k] = ImageTexture.create_from_image(img2)
					loaded = "file"
			print("CHAR_TEX ", k, " via=", loaded, " size=", tex[k].get_size() if tex.has(k) else "MISSING")

	MAT["ground"] = pbr("aerial_sand", Vector2(26, 18), Color(0.24, 0.30, 0.20))
	MAT["mud"] = pbr("aerial_sand", Vector2(3, 3), Color(0.25, 0.19, 0.14))
	MAT["road"] = pbr("aerial_sand", Vector2(14, 2), Color(0.42, 0.36, 0.28))
	MAT["planks"] = pbr("weathered_brown_planks", Vector2(1.2, 1.2), Color(0.72, 0.62, 0.50))
	MAT["planks_dark"] = pbr("weathered_brown_planks", Vector2(1.0, 1.0), Color(0.48, 0.40, 0.33))
	MAT["house_wall"] = pbr("painted_plaster_wall", Vector2(2.5, 1.4), Color(0.60, 0.56, 0.50))
	MAT["barn_red"] = pbr("weathered_brown_planks", Vector2(3, 1.8), Color(0.62, 0.30, 0.24))
	MAT["bark"] = pbr("dark_paneled_wood", Vector2(2, 3), Color(0.62, 0.48, 0.36))
	MAT["leaf"] = std(Color(0.10, 0.19, 0.12), 0.98)
	MAT["leaf2"] = std(Color(0.21, 0.36, 0.22), 0.95)
	MAT["roof"] = pbr("roof_slates_02", Vector2(3, 2), Color(0.40, 0.41, 0.45))
	MAT["brick"] = std(Color(0.48, 0.28, 0.22), 0.95)
	MAT["trim"] = std(Color(0.85, 0.82, 0.74), 0.85)
	MAT["door"] = std(Color(0.32, 0.20, 0.14), 0.9)
	MAT["pole"] = std(Color(0.34, 0.26, 0.18), 0.95)
	MAT["rope"] = std(Color(0.72, 0.64, 0.50), 0.98)
	MAT["olive"] = std(Color(0.32, 0.38, 0.24), 0.72, 0.25)
	MAT["canvas_olive"] = pbr("denim_fabric", Vector2(3, 2), Color(0.42, 0.46, 0.32))
	MAT["tire"] = std(Color(0.08, 0.08, 0.09), 0.95)
	MAT["hub"] = std(Color(0.45, 0.46, 0.42), 0.5, 0.6)
	MAT["glass"] = std(Color(0.22, 0.34, 0.46), 0.06, 0.85)
	MAT["steel"] = std(Color(0.55, 0.58, 0.60), 0.38, 0.8)
	MAT["silo"] = std(Color(0.62, 0.64, 0.63), 0.55, 0.55)
	MAT["silo_top"] = std(Color(0.48, 0.50, 0.50), 0.6, 0.5)
	MAT["bomb_body"] = tex_mat("res://assets/gen/gen_bomb.jpg", 0.42, 0.55, Vector2(2, 1))
	MAT["bomb_band"] = std(Color(0.78, 0.62, 0.20), 0.45, 0.4)
	MAT["bomb_fin"] = std(Color(0.36, 0.40, 0.33), 0.5, 0.5)
	MAT["chute"] = tex_mat("res://assets/gen/gen_canvas.jpg", 0.94, 0.0, Vector2(5, 2), Color(1.08, 1.05, 0.92))
	MAT["chute2"] = tex_mat("res://assets/gen/gen_canvas.jpg", 0.96, 0.0, Vector2(5, 2), Color(0.82, 0.84, 0.70))
	MAT["plane_body"] = tex_mat("res://assets/gen/gen_aircraft.jpg", 0.85, 0.55, Vector2(3, 1), Color(0.92, 0.95, 1.0), "res://assets/gen/gen_aircraft_rough.png")
	MAT["plane_wing"] = tex_mat("res://assets/gen/gen_aircraft.jpg", 0.9, 0.5, Vector2(2, 2), Color(0.82, 0.86, 0.92), "res://assets/gen/gen_aircraft_rough.png")
	MAT["window_warm"] = emissive(Color(1.0, 0.72, 0.38), 0.68)
	MAT["window_dim"] = emissive(Color(0.85, 0.62, 0.34), 0.35)
	MAT["bulb"] = emissive(Color(1.0, 0.86, 0.58), 0.60)
	MAT["nav_red"] = emissive(Color(1.0, 0.16, 0.12), 1.4)
	MAT["nav_green"] = emissive(Color(0.2, 1.0, 0.45), 1.2)
	MAT["paper"] = std(Color(0.93, 0.90, 0.82), 0.9)
	MAT["cabinet"] = std(Color(0.38, 0.42, 0.40), 0.55, 0.5)
	MAT["desk"] = pbr("weathered_brown_planks", Vector2(1.6, 0.8), Color(0.55, 0.42, 0.30))
	MAT["red_stamp"] = std(Color(0.72, 0.16, 0.14), 0.7)
	MAT["hay"] = std(Color(0.72, 0.58, 0.32), 0.98)
	MAT["puddle"] = std(Color(0.16, 0.24, 0.36), 0.04, 0.92)
	MAT["rock"] = std(Color(0.30, 0.30, 0.29), 0.98)
	MAT["safe_green"] = emissive(Color(0.25, 0.85, 0.42), 0.9)
	arm_mat = emissive(Color(0.9, 0.22, 0.16), 0.45)
	MAT["arm_red"] = arm_mat
	MAT["tile_roof"] = pbr("roof_slates_02", Vector2(2.6, 1.8), Color(0.30, 0.28, 0.27))
	MAT["canvas_wall"] = pbr("yellow_plaster", Vector2(2.4, 1.4), Color(0.78, 0.68, 0.52))
	MAT["stone"] = pbr("sandstone_blocks_08", Vector2(2.6, 1.6), Color(0.66, 0.62, 0.55))
	MAT["dome_top"] = std(Color(0.54, 0.52, 0.49), 0.72, 0.18)
	MAT["river"] = std(Color(0.14, 0.26, 0.40), 0.05, 0.92)
	MAT["lantern_warm"] = emissive(Color(1.0, 0.66, 0.34), 0.9)
	MAT["cloud_smoke"] = alpha_mat(Color(0.58, 0.54, 0.50, 0.66))
	MAT["cloud_big"] = alpha_mat(Color(0.42, 0.38, 0.35, 0.88))
	MAT["wet_mud"] = std(Color(0.23, 0.18, 0.13), 0.52, 0.02)
	# ambientCG CC0 PavingStones036 (CI zip fetch) — Hiroshima street hardscape
	var acg := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/pbr_ambient/PavingStones036_1K-JPG_Color.jpg"):
		acg.albedo_texture = load("res://assets/pbr_ambient/PavingStones036_1K-JPG_Color.jpg")
		acg.normal_enabled = true
		acg.normal_texture = load("res://assets/pbr_ambient/PavingStones036_1K-JPG_NormalGL.jpg")
		acg.normal_scale = 0.8
		acg.roughness_texture = load("res://assets/pbr_ambient/PavingStones036_1K-JPG_Roughness.jpg")
		acg.ao_enabled = true
		acg.ao_texture = load("res://assets/pbr_ambient/PavingStones036_1K-JPG_AmbientOcclusion.jpg")
	acg.albedo_color = Color(0.72, 0.68, 0.62)
	acg.set("texture_repeat", 1)
	acg.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	acg.uv1_scale = Vector3(10, 2, 1)
	acg.roughness = 1.0
	MAT["city_street"] = acg
	MAT["panel_metal"] = tex_mat("res://assets/gen/gen_aircraft.jpg", 0.62, 0.55, Vector2(1.4, 1.4), Color(0.52, 0.58, 0.56), "res://assets/gen/gen_aircraft_rough.png")
	MAT["mud_dark"] = std(Color(0.13, 0.10, 0.08), 0.32, 0.05)

	# ---- soft night environment (readable, calm) ----
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_m := ProceduralSkyMaterial.new()
	sky_m.sky_top_color = Color(0.03, 0.06, 0.16)
	sky_m.sky_horizon_color = Color(0.10, 0.15, 0.27)
	sky_m.ground_bottom_color = Color(0.05, 0.07, 0.10)
	sky_m.ground_horizon_color = Color(0.16, 0.20, 0.28)
	sky_m.sun_angle_max = 8.0
	sky_m.sky_curve = 0.28
	sky_m.sky_energy_multiplier = 0.72
	sky_mat = sky_m
	sky.sky_material = sky_m
	if ResourceLoader.exists("res://assets/satara_night_no_lamps_1k.hdr"):
		var pano := PanoramaSkyMaterial.new()
		pano.panorama = load("res://assets/satara_night_no_lamps_1k.hdr")
		pano.energy_multiplier = 0.20
		sky.sky_material = pano
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.background_energy_multiplier = 0.34
	env_ref = env
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.42, 0.50, 0.68)
	env.ambient_light_energy = 0.95
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.fog_enabled = true
	env.fog_light_color = Color(0.16, 0.22, 0.36)
	env.fog_density = 0.0016
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_strength = 0.7
	env.glow_bloom = 0.08
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.06
	env.adjustment_contrast = 1.03
	we.environment = env
	add_child(we)
	moon_light = DirectionalLight3D.new()
	moon_light.rotation_degrees = Vector3(-48, -35, 0)
	moon_light.light_color = Color(0.72, 0.82, 1.0)
	moon_light.light_energy = 0.74
	moon_light.shadow_enabled = true
	moon_light.shadow_opacity = 0.62
	moon_light.shadow_blur = 1.6
	moon_light.light_angular_distance = 1.2
	moon_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon_light.directional_shadow_max_distance = 60.0
	add_child(moon_light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-35, 130, 0)
	fill.light_color = Color(0.55, 0.62, 0.82)
	fill.light_energy = 0.34
	fill.shadow_enabled = false
	add_child(fill)
	flash_light = OmniLight3D.new()
	flash_light.position = Vector3(0, 3.2, 3.0)
	flash_light.light_color = Color(1.0, 0.45, 0.25)
	flash_light.light_energy = 0.0
	flash_light.omni_range = 14.0
	add_child(flash_light)

	cam = Camera3D.new()
	cam.fov = 50.0
	add_child(cam)
	var probe := ReflectionProbe.new()
	probe.position = Vector3(0, 3.0, 2.0)
	probe.size = Vector3(26, 14, 26)
	probe.intensity = 0.55
	probe.max_distance = 40.0
	add_child(probe)

	var root := Node3D.new()
	add_child(root)

	# Hiroshima daylight HDRI sky dome (CC0 qwantani_morning_puresky):
	# equirect panorama on an inside-out sphere over the city, alpha-crossfaded
	# from the NC night HDRI during the comparison insert and back on return.
	if ResourceLoader.exists("res://assets/qwantani_morning_puresky_1k.hdr"):
		var dome_sh := Shader.new()
		dome_sh.code = "shader_type spatial;\nrender_mode unshaded, blend_mix, depth_draw_never, cull_front, fog_disabled;\nuniform sampler2D pano : filter_linear_mipmap;\nuniform float fade = 0.0;\nvarying vec3 wp;\nvoid vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }\nvoid fragment() { vec3 dir = normalize(wp - vec3(-31.0, 2.0, -13.0)); dir.y = dir.y * 0.38 + 0.10; dir = normalize(dir); vec2 uv = vec2(atan(dir.x, dir.z) / 6.28318 + 0.05, acos(clamp(dir.y, -1.0, 1.0)) / 3.14159); vec3 col = texture(pano, uv).rgb; ALBEDO = (col / (1.0 + col * 1.6)) * vec3(0.72, 0.82, 1.02); ALPHA = fade; }"
		day_dome_mat = ShaderMaterial.new()
		day_dome_mat.shader = dome_sh
		day_dome_mat.set_shader_parameter("pano", load("res://assets/qwantani_morning_puresky_1k.hdr"))
		day_dome_mat.set_shader_parameter("fade", 0.0)
		var dome_mi := MeshInstance3D.new()
		var dome_mesh := SphereMesh.new()
		dome_mesh.radius = 58.0
		dome_mesh.height = 116.0
		dome_mesh.radial_segments = 48
		dome_mesh.rings = 24
		dome_mesh.material = day_dome_mat
		dome_mi.mesh = dome_mesh
		dome_mi.position = Vector3(-31, 2.0, -13)
		dome_mi.rotation_degrees.y = 72.0
		dome_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(dome_mi)
		var city_probe := ReflectionProbe.new()
		city_probe.position = Vector3(-31, 5.0, -10)
		city_probe.size = Vector3(36, 18, 36)
		city_probe.intensity = 0.5
		city_probe.max_distance = 55.0
		add_child(city_probe)

	# ground + road + puddles
	box(root, Vector3(6, -0.26, -4), Vector3(150, 0.5, 90), MAT["ground"], Vector3.ZERO, false)
	box(root, Vector3(4, 0.015, 8.6), Vector3(90, 0.05, 2.4), MAT["road"], Vector3(0, -4, 0), false)
	for i in range(9):
		var px := -24.0 + hashf(i, 51) * 34.0
		var pz := -6.0 + hashf(i, 52) * 13.0
		var pd := cyl(root, Vector3(px, 0.03, pz), 0.7 + hashf(i, 53) * 0.9, 0.03, MAT["puddle"], Vector3.ZERO, 22)
		pd.scale = Vector3(1.5, 1, 0.8)
		pd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# grass tufts + rocks scatter
	for i in range(90):
		var x := -34.0 + hashf(i, 61) * 84.0
		var z := -18.0 + hashf(i, 62) * 30.0
		if absf(z - 6.5) < 2.2:
			continue
		var s := 0.16 + hashf(i, 63) * 0.30
		var tuft := sph(root, Vector3(x, s * 0.30, z), Vector3(s * 1.9, s * 0.62, s * 1.9), MAT["leaf"])
		tuft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in range(22):
		var x := -32.0 + hashf(i, 71) * 80.0
		var z := -16.0 + hashf(i, 72) * 27.0
		var s := 0.14 + hashf(i, 73) * 0.42
		sph(root, Vector3(x, s * 0.35, z), Vector3(s * 1.7, s, s * 1.4), MAT["rock"], Vector3(0, hashf(i, 74) * 90.0, 0))

	# stars + moon
	for i in range(140):
		var sx := -70.0 + hashf(i, 81) * 140.0
		var sy := 17.0 + hashf(i, 82) * 34.0
		var st := sph(root, Vector3(sx, sy, -55.0 - hashf(i, 83) * 20.0), Vector3.ONE * (0.10 + hashf(i, 84) * 0.16), emissive(Color(0.9, 0.94, 1.0), 0.8))
		st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stars.append(st)
	sph(root, Vector3(26, 24, -58), Vector3(4.6, 4.6, 1.2), emissive(Color(0.82, 0.86, 0.94), 0.42))
	sph(root, Vector3(25.2, 24.5, -57.6), Vector3(0.7, 0.7, 0.4), std(Color(0.78, 0.80, 0.86), 0.9))

	# hero tree (real scanned broadleaf) + 2 background island_tree_02,
	# kenney pines for the far line, grass clumps. No sphere foliage anywhere.
	load_model(root, "island_tree_02/island_tree_02_simplified.glb", Vector3(0, -0.05, -0.9), 128.0, 2.2)
	load_model(root, "island_tree_02/island_tree_02_simplified.glb", Vector3(-9.5, -0.05, -7.5), 40.0, 1.35)
	load_model(root, "island_tree_02/island_tree_02_simplified.glb", Vector3(21.0, -0.05, -12.0), 210.0, 1.45)
	for tp in [[8.5, -9.0, 4.6], [-17.0, -18.0, 5.2], [33.0, -8.0, 4.4], [-38.0, -4.0, 4.2], [10.8, 6.8, 3.8], [-14.5, 4.5, 4.0]]:
		load_model(root, "kenney_tree_pineTallA_detailed/tree_pineTallA_detailed.glb", Vector3(tp[0], 0, tp[1]), hashf(int(tp[0] * 10.0), 7) * 180.0, tp[2], Color(0.30, 0.42, 0.34), 0.95)
	for i in range(14):
		var px3 := -46.0 + i * 7.2 + hashf(i, 95) * 3.0
		load_model(root, "kenney_tree_pineTallA_detailed/tree_pineTallA_detailed.glb", Vector3(px3, 0, -25.0 - hashf(i, 96) * 6.0), hashf(i, 98) * 180.0, 4.8 + hashf(i, 97) * 1.8, Color(0.28, 0.40, 0.33), 0.95)
	# low vegetation clumps at the former shrub spots: crossed grass patches
	# (shrub_01 dropped from the render snapshot to fit the push size cap)
	for sp2 in [[-3.9, 1.9, 20.0], [4.9, -3.4, 140.0], [-7.2, -3.2, 75.0], [13.6, 3.1, 300.0], [23.8, 2.2, 45.0], [-12.8, 0.6, 190.0]]:
		load_model(root, "grass_medium_01/grass_medium_01_1k.gltf", Vector3(sp2[0], 0, sp2[1]), sp2[2], 2.3, Color(0.42, 0.54, 0.42), 0.95)
		load_model(root, "grass_medium_01/grass_medium_01_1k.gltf", Vector3(sp2[0] + 0.35, 0, sp2[1] + 0.2), sp2[2] + 75.0, 1.9, Color(0.46, 0.56, 0.44), 0.95)
	# foreground grass patches (real scanned grass rows)
	for gp in [[-2.6, 3.4, 12.0], [2.9, 3.9, -18.0], [-5.8, 0.9, 65.0], [7.6, 1.4, 30.0], [14.6, 3.6, -25.0], [20.4, 3.2, 40.0], [25.2, 1.8, 8.0]]:
		load_model(root, "grass_medium_01/grass_medium_01_1k.gltf", Vector3(gp[0], 0.0, gp[1]), gp[2], 1.55, Color(0.48, 0.58, 0.46), 0.95)
	# --- round 3 asset pipeline: Poly Haven CC0 shrubs/grass/rocks (CI fetch) ---
	for shp in [[-4.2, 2.6, 30.0, 0.85], [5.4, 3.1, 120.0, 0.75], [-8.8, -1.8, 70.0, 1.0], [12.8, -5.8, 200.0, 0.9], [22.8, 3.4, 15.0, 0.8], [-13.5, 3.8, 160.0, 0.95]]:
		load_model(root, "shrub_02/shrub_02_1k.gltf", Vector3(shp[0], 0, shp[1]), shp[2], shp[3], Color(0.50, 0.62, 0.50), 0.95)
	for shp in [[3.1, -2.9, 55.0, 0.9], [-6.4, 4.4, 140.0, 0.8], [15.2, 4.6, 90.0, 0.85], [24.6, -2.2, 210.0, 0.9], [-16.2, -3.4, 25.0, 1.0]]:
		load_model(root, "shrub_03/shrub_03_1k.gltf", Vector3(shp[0], 0, shp[1]), shp[2], shp[3], Color(0.52, 0.64, 0.52), 0.95)
	for i in range(26):
		var gx := -20.0 + hashf(i, 401) * 48.0
		var gz := -7.0 + hashf(i, 402) * 13.0
		if absf(gz - 6.5) < 2.0 or (absf(gx) < 2.6 and gz > -0.5):
			continue
		load_model(root, "grass_medium_02/grass_medium_02_1k.gltf", Vector3(gx, 0, gz), hashf(i, 403) * 180.0, 1.7 + hashf(i, 404) * 1.3, Color(0.50, 0.62, 0.48), 0.95)
	for rp in [[-3.2, -3.8, 40.0, 2.6], [7.9, 0.6, 130.0, 2.0], [14.2, -4.8, 75.0, 3.0], [-11.8, 5.2, 190.0, 2.2], [20.9, 5.6, 20.0, 2.4]]:
		load_model(root, "rock_07/rock_07_1k.gltf", Vector3(rp[0], 0, rp[1]), rp[2], rp[3], Color(0.78, 0.80, 0.82), 0.95)
	for rp in [[2.2, 4.9, 95.0, 2.2], [-7.4, -5.6, 160.0, 2.8], [18.6, -6.2, 45.0, 2.4], [26.5, 3.8, 120.0, 2.0]]:
		load_model(root, "rock_09/rock_09_1k.gltf", Vector3(rp[0], 0, rp[1]), rp[2], rp[3], Color(0.76, 0.79, 0.81), 0.95)
	# --- Megascans photogrammetry field dressing (ephemeral CI fetch) ---
	load_mega(root, "forest_boulder/wgosajs_tier_3.gltf", Vector3(-5.9, 0, -2.6), 48.0, 1.15)
	load_mega(root, "forest_boulder/wgosajs_tier_3.gltf", Vector3(11.6, 0, 3.9), 170.0, 0.8)
	load_mega(root, "dead_shrubs/vdknafgha_tier_3.gltf", Vector3(-2.9, 0, 4.35), 25.0, 1.0)
	load_mega(root, "dead_shrubs/vdknafgha_tier_3.gltf", Vector3(8.9, 0, -3.1), 140.0, 0.85)
	load_mega(root, "dead_shrubs/vdknafgha_tier_3.gltf", Vector3(19.4, 0, 4.9), 80.0, 0.9)
	for i in range(16):
		var dx := -18.0 + hashf(i, 411) * 46.0
		var dz := -6.5 + hashf(i, 412) * 12.0
		if absf(dz - 6.5) < 2.0 or (absf(dx) < 2.4 and dz > 0.0):
			continue
		load_mega(root, "dry_grass/tbbqejqr_tier_3.gltf", Vector3(dx, 0, dz), hashf(i, 413) * 180.0, 1.5 + hashf(i, 414) * 1.1)
	# foreground framing: dark branch silhouettes at frame edges (hook/crater)
	beam(root, Vector3(-5.6, 5.6, 3.2), Vector3(-2.7, 4.55, 2.4), 0.075, MAT["bark"], 7)
	beam(root, Vector3(-3.6, 4.95, 2.7), Vector3(-2.2, 5.35, 2.2), 0.045, MAT["bark"], 6)
	beam(root, Vector3(13.2, 5.2, 4.6), Vector3(15.6, 4.35, 3.9), 0.07, MAT["bark"], 7)
	beam(root, Vector3(14.6, 4.7, 4.2), Vector3(16.1, 5.15, 3.7), 0.04, MAT["bark"], 6)

	# farmhouse: quaternius house + warm emissive windows + porch lamp pool
	var farm := load_model(root, "quaternius_house/quaternius_house.glb", Vector3(-11.5, 0, -14.5), 14.0, 1.72, Color(0.72, 0.67, 0.60), 0.92)
	for wx2 in [-1.05, 0.0, 1.05]:
		box(farm, Vector3(wx2, 0.95, 1.58), Vector3(0.52, 0.72, 0.05), MAT["window_warm"], Vector3.ZERO, false)
		box(farm, Vector3(wx2, 0.95, 1.62), Vector3(0.58, 0.06, 0.04), MAT["trim"], Vector3.ZERO, false)
		box(farm, Vector3(wx2, 0.95, 1.62), Vector3(0.06, 0.78, 0.04), MAT["trim"], Vector3.ZERO, false)
	box(farm, Vector3(0.0, 1.95, 1.58), Vector3(0.46, 0.56, 0.05), MAT["window_warm"], Vector3.ZERO, false)
	sph(farm, Vector3(0.62, 1.35, 1.75), Vector3(0.16, 0.16, 0.16), MAT["bulb"])
	var farm_lamp := OmniLight3D.new()
	farm_lamp.position = Vector3(-10.6, 2.4, -11.6)
	farm_lamp.light_color = Color(1.0, 0.72, 0.42)
	farm_lamp.light_energy = 0.6
	farm_lamp.omni_range = 8.0
	root.add_child(farm_lamp)
	# ROUND4 farmhouse: Megascans modular building + gable pediment (x0.01 cm kit)
	mega_building(root, Vector3(-13.5, 0, -17.5), 16.0, 0.55, 1)
	kit_piece(root, "modular_gable/SM_xgnnchvdw_tier_3.gltf", 0, Vector3(-15.6, 4.1, -15.9), 16.0, Vector3.ONE * 0.01)
	# big barn model + silo
	load_model(root, "quaternius_big_barn/quaternius_big_barn.glb", Vector3(25.0, 0, -25.0), -12.0, 0.92, Color(0.68, 0.60, 0.57), 0.94)
	cyl(root, Vector3(30.6, 3.4, -26.2), 1.25, 6.8, MAT["silo"], Vector3.ZERO, 20)
	sph(root, Vector3(30.6, 6.85, -26.2), Vector3(2.55, 1.5, 2.55), MAT["silo_top"])
	build_city(root)
	# military trucks: armored + cargo, olive-desaturated, headlight pools
	var tk1 := load_model(root, "quaternius_truck_armored/quaternius_truck_armored.glb", Vector3(-7.6, 0, -3.6), 68.0, 0.95, Color(0.44, 0.51, 0.37), 0.85)
	var tk2 := load_model(root, "quaternius_truck/quaternius_truck.glb", Vector3(9.8, 0, -4.6), 112.0, 0.95, Color(0.44, 0.51, 0.37), 0.85)
	for tk in [tk1, tk2]:
		for hx3 in [-0.72, 0.72]:
			sph(tk, Vector3(hx3, 0.92, 2.62), Vector3(0.30, 0.30, 0.16), MAT["bulb"])
		var hl2 := SpotLight3D.new()
		hl2.position = Vector3(0, 1.0, 2.7)
		hl2.rotation_degrees = Vector3(-6, 180, 0)
		hl2.light_color = Color(1.0, 0.82, 0.55)
		hl2.light_energy = 0.85
		hl2.spot_range = 17.0
		hl2.spot_angle = 26.0
		tk.add_child(hl2)
	# street lamp by the road (real model) + warm pool
	load_model(root, "street_lamp_01/street_lamp_01_1k.gltf", Vector3(-8.9, 0, 8.6), 160.0, 1.0)
	var lamp_pool := OmniLight3D.new()
	lamp_pool.position = Vector3(-8.7, 3.7, 8.4)
	lamp_pool.light_color = Color(1.0, 0.78, 0.50)
	lamp_pool.light_energy = 0.55
	lamp_pool.omni_range = 8.5
	root.add_child(lamp_pool)
	# hay bales, crates, barrels
	for p in [Vector3(-4.5, 0.53, -5.5), Vector3(6.2, 0.53, -4.2), Vector3(19.5, 0.53, -6.5), Vector3(-18.5, 0.53, -3.5)]:
		cyl(root, p, 0.55, 1.05, MAT["hay"], Vector3(90, 0, 20), 18)
		var hdisc := cyl(root, Vector3(p.x + 0.15, 0.02, p.z + 0.1), 0.72, 0.02, alpha_mat(Color(0.02, 0.03, 0.06, 0.5)), Vector3.ZERO, 20)
		hdisc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	load_model(root, "wooden_military_crate/wooden_military_crate_1k.gltf", Vector3(3.4, 0, 2.6), 18.0, 1.15)
	load_model(root, "wooden_military_crate/wooden_military_crate_1k.gltf", Vector3(4.45, 0, 2.1), -24.0, 1.0)
	load_model(root, "wooden_military_crate/wooden_military_crate_1k.gltf", Vector3(3.65, 0.50, 2.5), 42.0, 0.95)
	load_model(root, "ammo_box/ammo_box_1k.gltf", Vector3(2.55, 0, 1.75), 30.0, 2.3)
	load_model(root, "ammo_box/ammo_box_1k.gltf", Vector3(2.85, 0, 1.45), -15.0, 2.3)
	load_model(root, "ammo_box/ammo_box_1k.gltf", Vector3(-4.9, 0, 2.9), 70.0, 2.3)
	load_model(root, "wooden_military_crate/wooden_military_crate_1k.gltf", Vector3(20.6, 0, 1.9), -35.0, 1.05)
	load_model(root, "ammo_box/ammo_box_1k.gltf", Vector3(19.7, 0, 1.55), 12.0, 2.3)
	for p in [Vector3(-3.6, 0.45, 2.8), Vector3(-4.35, 0.45, 2.4), Vector3(22.5, 0.45, 1.5)]:
		cyl(root, p, 0.34, 0.9, MAT["olive"], Vector3.ZERO, 16)
		cyl(root, p + Vector3(0, 0.28, 0), 0.355, 0.08, MAT["steel"], Vector3.ZERO, 16)
	fence_run(root, Vector3(-16, 0, 1.8), Vector3(-5.2, 0, 0.6))
	fence_run(root, Vector3(5.4, 0, 0.8), Vector3(12.5, 0, 1.6))
	fence_run(root, Vector3(-16, 0, -8.5), Vector3(-6.0, 0, -9.5))
	# chimney smoke
	for i in range(10):
		var sm := sph(root, Vector3(-9.6, 5.6 + i * 0.35, -15.2), Vector3.ONE * (0.4 + i * 0.09), alpha_mat(Color(0.75, 0.80, 0.88, 0.11)))
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smoke.append(sm)

	# bomb 1 hanging in hero tree + chute draped
	bomb1 = make_bomb(root, 1.0)
	bomb1.position = Vector3(0.55, 3.55, -0.7)
	bomb1.rotation_degrees = Vector3(6, -18, -38)
	chute1 = make_chute(root)
	chute1.position = Vector3(0.1, 5.15, -1.0)
	chute1.rotation_degrees = Vector3(10, 0, 14)
	chute1.scale = Vector3(1.05, 0.82, 1.05)
	beam(root, Vector3(0.1, 5.0, -1.0), Vector3(0.55, 4.15, -0.7), 0.025, MAT["rope"], 6)
	beam(root, Vector3(-0.9, 5.3, -1.4), Vector3(0.2, 4.3, -0.8), 0.02, MAT["rope"], 6)

	# plane in sky (breakup event)
	plane = make_plane(root)
	plane.scale = Vector3.ONE * 1.0
	plane.position = Vector3(-26, 14.5, -20)
	plane.rotation_degrees = Vector3(0, 8, 2)
	flash_ball = sph(root, Vector3(0, 12, -16), Vector3.ONE * 0.1, alpha_mat(Color(1.0, 0.62, 0.30, 0.13)))
	flash_ball.visible = false
	for i in range(18):
		var d := box(root, Vector3(-30, 13, -20), Vector3(1.3 + hashf(i, 5) * 2.2, 0.18, 1.0 + hashf(i, 6) * 1.6), MAT["plane_wing"], Vector3(hashf(i, 7) * 90.0, hashf(i, 8) * 90.0, 0))
		d.visible = false
		debris.append(d)

	# wreckage on ground left
	wreck_ref = Node3D.new()
	var wreck := wreck_ref
	wreck.position = Vector3(-20.5, 0, -8.0)
	wreck.rotation_degrees.y = 32
	root.add_child(wreck)
	cyl(wreck, Vector3(0, 0.85, 0), 0.85, 6.5, std(Color(0.38, 0.39, 0.40), 0.7, 0.3), Vector3(0, 0, 96), 18)
	box(wreck, Vector3(1.2, 0.35, 1.8), Vector3(2.4, 0.2, 5.5), MAT["plane_wing"], Vector3(6, -18, 4))
	box(wreck, Vector3(-3.4, 1.5, 0), Vector3(1.7, 2.7, 0.22), MAT["plane_wing"], Vector3(0, 0, 24))
	for i in range(12):
		box(wreck, Vector3(-3.5 + hashf(i, 15) * 8.0, 0.18, -2.5 + hashf(i, 16) * 5.0), Vector3(0.5 + hashf(i, 17), 0.14, 0.4 + hashf(i, 18) * 0.8), MAT["plane_wing"], Vector3(hashf(i, 19) * 30.0, hashf(i, 20) * 120.0, 0))
	for i in range(12):
		var ft := sph(root, Vector3(-30, 13, -16), Vector3.ONE * 0.6, alpha_mat(Color(1.0, 0.50, 0.18, 0.42)))
		ft.visible = false
		fire_trail.append(ft)
	for i in range(22):
		var st2 := sph(root, Vector3(-30, 13, -16), Vector3.ONE * 0.8, alpha_mat(Color(0.32, 0.31, 0.32, 0.52)))
		st2.visible = false
		smoke_trail.append(st2)
	for i in range(4):
		var ef := sph(root, Vector3(0, 12, -14), Vector3.ONE * 0.5, emissive(Color(1.0, 0.55, 0.20), 1.5))
		ef.visible = false
		engine_fire.append(ef)
	load_mega(root, "concrete_rubble_pile/tgdtfg0da_tier_3.gltf", Vector3(-18.2, 0, -5.4), 65.0, 0.7)
	load_mega(root, "bricks_rubble/rjgse_tier_3.gltf", Vector3(-22.6, 0.02, -6.2), 15.0, 1.7)
	fire_light = OmniLight3D.new()
	fire_light.position = Vector3(-19, 1.4, -4.2)
	fire_light.light_color = Color(1.0, 0.55, 0.28)
	fire_light.light_energy = 0.5
	fire_light.omni_range = 9.0
	root.add_child(fire_light)
	for i in range(7):
		sph(root, Vector3(-19.6 + hashf(i, 25) * 1.6, 0.55 + hashf(i, 26) * 0.7, -4.6 + hashf(i, 27) * 0.9), Vector3(0.5, 0.85, 0.5), emissive(Color(1.0, 0.52, 0.20), 0.85))

	# crater + bomb2 (right zone x=17)
	# dug-in crater: dark wet bowl, raised rim clods, inner mud layers, puddles
	var bowl := cyl(root, Vector3(17, 0.16, -1.5), 0.85, 0.62, MAT["mud_dark"], Vector3.ZERO, 30, 2.75)
	bowl.scale = Vector3(1.28, 1, 0.92)
	bowl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wet := cyl(root, Vector3(17, 0.30, -1.5), 1.55, 0.16, MAT["wet_mud"], Vector3.ZERO, 30, 2.15)
	wet.scale = Vector3(1.28, 1, 0.92)
	wet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ring in range(3):
		var rr0 := 2.55 + ring * 0.55
		for i in range(26):
			var ang := TAU * i / 26.0 + ring * 0.35
			var rr := rr0 + hashf(i + ring * 40, 31) * 0.45
			var s := (0.42 + hashf(i + ring * 40, 32) * 0.62) * (1.0 - ring * 0.22)
			sph(root, Vector3(17 + cos(ang) * rr * 1.22, s * (0.34 - ring * 0.08), -1.5 + sin(ang) * rr * 0.88), Vector3(s * 2.1, s * 0.42, s * 1.8), MAT["wet_mud"] if ring < 2 else MAT["mud_dark"], Vector3(hashf(i, 34) * 24.0, hashf(i, 33) * 90.0, 0))
	for pp2 in [Vector3(15.9, 0.40, -0.6), Vector3(18.3, 0.38, -2.5), Vector3(17.4, 0.36, -0.2)]:
		var cp := cyl(root, pp2, 0.55, 0.025, MAT["puddle"], Vector3.ZERO, 22)
		cp.scale = Vector3(1.7, 1, 0.85)
		cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bomb2 = make_bomb(root, 1.18)
	bomb2.position = Vector3(17, 0.62, -1.5)
	bomb2.rotation_degrees = Vector3(18, 24, 57)
	# no-dig fence + sign board around crater
	fence_run(root, Vector3(12.8, 0, 2.7), Vector3(21.2, 0, 2.7))
	fence_run(root, Vector3(12.8, 0, 1.9), Vector3(12.8, 0, -4.6))
	fence_run(root, Vector3(21.2, 0, 1.9), Vector3(21.2, 0, -4.6))
	tape_group = police_tape(root)
	load_mega(root, "concrete_rubble_pile/tgdtfg0da_tier_3.gltf", Vector3(14.1, 0, 1.9), 30.0, 0.62)
	load_mega(root, "bricks_rubble/rjgse_tier_3.gltf", Vector3(19.9, 0.02, 0.9), -45.0, 1.5)
	load_mega(root, "bricks_rubble/rjgse_tier_3.gltf", Vector3(15.2, 0.02, -4.3), 80.0, 1.25)
	# mud splash puffs
	for i in range(26):
		var pf := sph(root, Vector3(17, 0.6, -1.5), Vector3.ONE * 0.4, alpha_mat(Color(0.44, 0.37, 0.29, 0.22)) if i % 3 else alpha_mat(Color(0.28, 0.21, 0.15, 0.50)))
		pf.visible = false
		puffs.append(pf)
	dust_ring = cyl(root, Vector3(17, 0.30, -1.5), 1.0, 0.42, alpha_mat(Color(0.55, 0.46, 0.36, 0.28)), Vector3.ZERO, 30, 1.35)
	dust_ring.visible = false
	dust_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# document / archive zone x=27 (desk under shelter, cabinets, wall)
	var doc := Node3D.new()
	doc.position = Vector3(27, 0, -3.5)
	doc.rotation_degrees.y = -8
	root.add_child(doc)
	box(doc, Vector3(0, 2.5, -2.2), Vector3(7.5, 5.0, 0.35), MAT["house_wall"])
	box(doc, Vector3(0, 5.15, -0.6), Vector3(8.0, 0.22, 4.2), MAT["roof"], Vector3(7, 0, 0))
	box(doc, Vector3(-3.85, 2.5, -0.4), Vector3(0.32, 5.0, 4.4), MAT["house_wall"])
	box(doc, Vector3(3.85, 2.5, -0.4), Vector3(0.32, 5.0, 4.4), MAT["house_wall"])
	box(doc, Vector3(0, 0.06, -0.3), Vector3(7.6, 0.12, 4.6), MAT["planks_dark"], Vector3.ZERO, false)
	for bx2 in [-2.6, 0.0, 2.6]:
		box(doc, Vector3(bx2, 4.92, -0.5), Vector3(0.22, 0.30, 4.3), MAT["planks_dark"], Vector3.ZERO, false)
	# shelves with archive boxes + books on right wall
	for sh_y in [1.7, 2.55, 3.4]:
		box(doc, Vector3(3.55, sh_y, -1.1), Vector3(0.55, 0.09, 2.6), MAT["planks_dark"], Vector3.ZERO, false)
		for bi2 in range(5):
			box(doc, Vector3(3.55, sh_y + 0.34, -2.15 + bi2 * 0.52), Vector3(0.42, 0.58, 0.40), MAT["canvas_wall"] if bi2 % 2 else MAT["planks"], Vector3.ZERO, false)
	# chair + desk props (phone, mug, book stack)
	box(doc, Vector3(-1.85, 0.62, 1.35), Vector3(0.95, 0.12, 0.9), MAT["planks_dark"])
	box(doc, Vector3(-1.85, 1.35, 1.75), Vector3(0.95, 1.35, 0.12), MAT["planks_dark"])
	for lx2 in [-2.22, -1.48]:
		for lz2 in [1.05, 1.65]:
			box(doc, Vector3(lx2, 0.30, lz2), Vector3(0.10, 0.60, 0.10), MAT["pole"])
	box(doc, Vector3(-1.35, 1.10, 0.15), Vector3(0.62, 0.20, 0.85), MAT["tire"], Vector3(0, 18, 0), false)
	cyl(doc, Vector3(1.15, 1.14, 0.75), 0.13, 0.26, MAT["paper"], Vector3.ZERO, 14)
	for bi3 in range(3):
		box(doc, Vector3(-1.55, 1.08 + bi3 * 0.13, -0.45), Vector3(0.85 - bi3 * 0.1, 0.12, 1.1 - bi3 * 0.12), MAT["planks_dark"] if bi3 % 2 else MAT["red_stamp"], Vector3(0, bi3 * 7.0, 0), false)
	for sx in [-3.4, 3.4]:
		cyl(doc, Vector3(sx, 2.45, 1.2), 0.09, 4.9, MAT["pole"], Vector3.ZERO, 9)
	for i in range(3):
		var cx := -2.7 + i * 1.15
		box(doc, Vector3(cx, 1.15, -1.75), Vector3(1.0, 2.3, 0.55), MAT["cabinet"])
		for dr in range(4):
			box(doc, Vector3(cx, 0.45 + dr * 0.52, -1.44), Vector3(0.82, 0.40, 0.05), MAT["steel"], Vector3.ZERO, false)
			box(doc, Vector3(cx, 0.45 + dr * 0.52, -1.40), Vector3(0.34, 0.07, 0.04), MAT["pole"], Vector3.ZERO, false)
	box(doc, Vector3(-2.9, 3.5, -2.0), Vector3(1.15, 1.45, 0.06), MAT["window_warm"], Vector3.ZERO, false)
	box(doc, Vector3(-2.9, 3.5, -1.96), Vector3(1.25, 0.08, 0.05), MAT["trim"], Vector3.ZERO, false)
	box(doc, Vector3(-2.9, 3.5, -1.96), Vector3(0.08, 1.55, 0.05), MAT["trim"], Vector3.ZERO, false)
	for i in range(9):
		box(doc, Vector3(-3.35 + hashf(i, 191) * 0.9, 3.05 + hashf(i, 192) * 0.85, -1.95), Vector3(0.025, 0.34 + hashf(i, 193) * 0.4, 0.02), std(Color(0.72, 0.82, 0.92), 0.15, 0.3), Vector3.ZERO, false)
	var stain := cyl(doc, Vector3(-0.15, 1.06, -0.38), 0.21, 0.012, std(Color(0.42, 0.28, 0.16), 0.95), Vector3.ZERO, 20)
	stain.scale = Vector3(1, 1, 0.82)
	var clip := cyl(doc, Vector3(0.85, 1.07, -0.55), 0.09, 0.025, MAT["steel"], Vector3.ZERO, 14)
	clip.scale = Vector3(0.65, 1, 1.5)
	beam(doc, Vector3(0.4, 4.9, 0.2), Vector3(0.4, 4.05, 0.2), 0.025, MAT["pole"], 6)
	sph(doc, Vector3(0.4, 3.95, 0.2), Vector3(0.34, 0.34, 0.34), MAT["bulb"])
	# framed map board on wall (in-world, no blank cards): dark board + route lines
	box(doc, Vector3(2.05, 3.15, -1.98), Vector3(2.6, 1.7, 0.07), MAT["planks_dark"], Vector3.ZERO, false)
	box(doc, Vector3(2.05, 3.15, -1.93), Vector3(2.35, 1.45, 0.04), std(Color(0.62, 0.58, 0.46), 0.95), Vector3.ZERO, false)
	beam(doc, Vector3(1.15, 2.75, -1.89), Vector3(2.0, 3.35, -1.89), 0.025, MAT["red_stamp"], 6)
	beam(doc, Vector3(2.0, 3.35, -1.89), Vector3(2.95, 3.05, -1.89), 0.025, MAT["red_stamp"], 6)
	sph(doc, Vector3(2.0, 3.35, -1.88), Vector3(0.14, 0.14, 0.06), MAT["red_stamp"])
	# desk + paper + lamp
	box(doc, Vector3(0.4, 0.92, 0.2), Vector3(3.9, 0.18, 1.9), MAT["desk"])
	for lx in [-1.1, 1.9]:
		for lz in [-0.4, 0.8]:
			box(doc, Vector3(lx, 0.44, lz), Vector3(0.14, 0.88, 0.14), MAT["pole"])
	doc_paper = Node3D.new()
	doc_paper.position = Vector3(0.25, 1.03, 0.25)
	doc_paper.rotation_degrees = Vector3(-4, -14, 0)
	doc.add_child(doc_paper)
	box(doc_paper, Vector3.ZERO, Vector3(1.55, 0.035, 2.05), MAT["paper"])
	for i in range(6):
		box(doc_paper, Vector3(-0.08, 0.035, -0.55 + i * 0.2), Vector3(0.85 - hashf(i, 43) * 0.25, 0.015, 0.07), std(Color(0.30, 0.30, 0.34), 0.9), Vector3.ZERO, false)
	var stamp := cyl(doc_paper, Vector3(0.28, 0.05, 0.52), 0.30, 0.03, MAT["red_stamp"], Vector3.ZERO, 24)
	stamp.scale = Vector3(1.35, 1, 0.8)
	cyl(doc, Vector3(1.75, 1.25, -0.25), 0.06, 0.55, MAT["steel"], Vector3(0, 0, -18), 9)
	cyl(doc, Vector3(1.62, 1.58, -0.25), 0.30, 0.34, emissive(Color(0.16, 0.48, 0.30), 0.35), Vector3.ZERO, 16, 0.16)
	sph(doc, Vector3(1.62, 1.46, -0.25), Vector3(0.30, 0.30, 0.30), MAT["bulb"])
	var dl := OmniLight3D.new()
	dl.position = Vector3(1.5, 1.7, 0.1)
	dl.light_color = Color(0.72, 0.92, 0.62)
	dl.light_energy = 0.65
	dl.omni_range = 6.5
	doc.add_child(dl)
	load_model(doc, "wooden_military_crate/wooden_military_crate_1k.gltf", Vector3(-2.2, 0, 0.9), 14.0, 1.1)
	load_model(doc, "wooden_military_crate/wooden_military_crate_1k.gltf", Vector3(2.6, 0, 0.8), -20.0, 0.95)
	load_model(doc, "ammo_box/ammo_box_1k.gltf", Vector3(-1.5, 1.02, 0.55), 24.0, 2.0)

	# SAFE switch macro panel (see-inside signature device) beside desk
	var panel := Node3D.new()
	panel.position = Vector3(30.7, 1.58, -1.1)
	panel.scale = Vector3.ONE * 0.84
	panel.rotation_degrees = Vector3(-6, -16, 0)
	root.add_child(panel)
	box(panel, Vector3.ZERO, Vector3(2.1, 2.7, 0.32), MAT["panel_metal"])
	box(panel, Vector3(0, 0, 0.18), Vector3(1.85, 2.45, 0.06), MAT["panel_metal"], Vector3.ZERO, false)
	safe_plate_mat = MAT["safe_green"]
	box(panel, Vector3(-0.48, 0.78, 0.24), Vector3(0.78, 0.52, 0.05), safe_plate_mat, Vector3.ZERO, false)
	box(panel, Vector3(0.48, 0.78, 0.24), Vector3(0.78, 0.52, 0.05), MAT["arm_red"], Vector3.ZERO, false)
	cyl(panel, Vector3(0, 0.05, 0.26), 0.34, 0.16, MAT["steel"], Vector3(90, 0, 0), 22)
	switch_lever = Node3D.new()
	switch_lever.position = Vector3(0, -0.02, 0.34)
	panel.add_child(switch_lever)
	# rest position: knob low-left, fully clear of the SAFE plate above
	beam(switch_lever, Vector3.ZERO, Vector3(-0.40, -0.46, 0.10), 0.075, MAT["steel"], 10)
	sph(switch_lever, Vector3(-0.44, -0.52, 0.12), Vector3(0.25, 0.25, 0.25), std(Color(0.55, 0.14, 0.12), 0.35, 0.15))
	safe_glow = OmniLight3D.new()
	safe_glow.position = Vector3(30.2, 1.9, 0.4)
	safe_glow.light_color = Color(0.45, 0.95, 0.55)
	safe_glow.light_energy = 0.12
	safe_glow.omni_range = 3.2
	root.add_child(safe_glow)
	for sx in [-0.85, 0.85]:
		for sy in [-1.12, 1.12]:
			cyl(panel, Vector3(sx, sy, 0.24), 0.07, 0.06, MAT["steel"], Vector3(90, 0, 0), 10)
	# in-world panel markings (engraved plates, not graphic overlay)
	var safe_lbl := Label3D.new()
	safe_lbl.text = "SAFE"
	safe_lbl.font_size = 96
	safe_lbl.pixel_size = 0.0044
	safe_lbl.modulate = Color(0.06, 0.20, 0.10)
	safe_lbl.position = Vector3(-0.48, 0.78, 0.30)
	panel.add_child(safe_lbl)
	var arm_lbl := Label3D.new()
	arm_lbl.text = "ARM"
	arm_lbl.font_size = 96
	arm_lbl.pixel_size = 0.0044
	arm_lbl.modulate = Color(0.35, 0.08, 0.06)
	arm_lbl.position = Vector3(0.48, 0.78, 0.30)
	panel.add_child(arm_lbl)
	for ry in [-0.62, -0.85, -1.08]:
		box(panel, Vector3(0, ry, 0.24), Vector3(1.25, 0.07, 0.03), MAT["steel"], Vector3.ZERO, false)
	beam(root, Vector3(30.2, 0, -2.9), Vector3(30.45, 0.55, -2.7), 0.07, MAT["pole"], 8)
	beam(root, Vector3(31.1, 0, -2.3), Vector3(30.8, 0.55, -2.5), 0.07, MAT["pole"], 8)

	# searchlights sweeping hero tree + crater
	searchlight(root, Vector3(-5.6, 0, 3.4), Vector3(0.4, 3.6, -0.8))
	searchlight(root, Vector3(6.4, 0, 3.8), Vector3(0.2, 4.2, -1.0))
	searchlight(root, Vector3(12.6, 0, 4.2), Vector3(17, 0.8, -1.5))
	# flag pole near truck
	cyl(root, Vector3(-8.6, 2.6, 1.2), 0.05, 5.2, MAT["steel"], Vector3.ZERO, 9)
	flag_cloth = Node3D.new()
	flag_cloth.position = Vector3(-8.6, 4.75, 1.2)
	root.add_child(flag_cloth)
	for i in range(7):
		box(flag_cloth, Vector3(0.55, 0.42 - i * 0.14, 0), Vector3(1.1, 0.13, 0.03), MAT["red_stamp"] if i % 2 == 0 else MAT["paper"], Vector3.ZERO, false)
	box(flag_cloth, Vector3(0.28, 0.28, 0.02), Vector3(0.5, 0.42, 0.03), std(Color(0.16, 0.22, 0.48), 0.9), Vector3.ZERO, false)

	# --- director's bible props ---
	# sodium warm pool vs cyan moon rim at hero tree
	var sodium := OmniLight3D.new()
	sodium.position = Vector3(4.6, 1.3, 2.6)
	sodium.light_color = Color(1.0, 0.58, 0.26)
	sodium.light_energy = 0.55
	sodium.omni_range = 7.5
	root.add_child(sodium)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-2.4, 5.4, -5.2)
	rim.light_color = Color(0.45, 0.75, 0.95)
	rim.light_energy = 0.65
	rim.omni_range = 9.0
	root.add_child(rim)
	# torn straps hanging from chute (flap in _update) + leaf caught in lines + dew
	strap1 = box(chute1, Vector3(0.9, -0.55, 0.5), Vector3(0.13, 1.05, 0.03), MAT["canvas_olive"])
	strap2 = box(chute1, Vector3(-1.15, -0.42, -0.3), Vector3(0.11, 0.8, 0.03), MAT["canvas_olive"])
	sph(chute1, Vector3(0.55, -1.05, 0.85), Vector3(0.34, 0.10, 0.22), std(Color(0.30, 0.48, 0.24), 0.95), Vector3(20, 30, 0))
	for i in range(14):
		var dew := sph(root, Vector3(-1.6 + hashf(i, 161) * 3.4, 2.6 + hashf(i, 162) * 2.6, -0.2 + hashf(i, 163) * 0.9), Vector3.ONE * 0.038, emissive(Color(0.75, 0.88, 1.0), 0.32))
		dew.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	firefly = sph(root, Vector3(-3, 2.2, 3.5), Vector3.ONE * 0.11, emissive(Color(0.85, 1.0, 0.45), 1.6))
	firefly.visible = false
	# breakup sparks + fluttering manual pages
	for i in range(16):
		var sk := sph(root, Vector3(0, 12, -14), Vector3.ONE * 0.09, emissive(Color(1.0, 0.72, 0.30), 1.8))
		sk.visible = false
		sparks.append(sk)
	for i in range(9):
		var pg := box(root, Vector3(0, 12, -14), Vector3(0.42, 0.02, 0.58), MAT["paper"])
		pg.visible = false
		pages.append(pg)
	# soldiers: flashlight cones, dust motes, dropped canteen + compass, bootprints
	for fc in [[-1.45, 1.25, 2.5], [1.85, 1.15, 2.2]]:
		var cone2 := cyl(root, Vector3.ZERO, 0.05, 4.6, cone_mat(Color(1.0, 0.88, 0.62, 0.15)), Vector3.ZERO, 20, 0.85)
		(cone2.mesh as CylinderMesh).cap_top = false
		(cone2.mesh as CylinderMesh).cap_bottom = false
		cone2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var src2 := Vector3(fc[0], fc[1], fc[2])
		var tgt2 := Vector3(0.45, 3.5, -0.7)
		cone2.transform = Transform3D(Basis(Quaternion(Vector3.UP, (tgt2 - src2).normalized())), (src2 + tgt2) * 0.5)
		flash_cones.append(cone2)
	for i in range(26):
		var mo := sph(root, Vector3(-1.2 + hashf(i, 171) * 2.6, 0.7 + hashf(i, 172) * 2.8, 0.4 + hashf(i, 173) * 1.8), Vector3.ONE * 0.035, alpha_mat(Color(1.0, 0.94, 0.78, 0.55)))
		mo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		motes.append(mo)
	cyl(root, Vector3(-0.35, 0.16, 2.15), 0.13, 0.30, MAT["olive"], Vector3(78, 0, 24), 12)
	cyl(root, Vector3(0.75, 0.035, 1.55), 0.14, 0.05, MAT["steel"], Vector3.ZERO, 16)
	for i in range(7):
		var bp := cyl(root, Vector3(-2.6 + i * 0.55, 0.02, 3.3 - i * 0.22), 0.16, 0.02, alpha_mat(Color(0.03, 0.04, 0.05, 0.38)), Vector3.ZERO, 14)
		bp.scale = Vector3(0.75, 1, 1.5)
		bp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# crater: tire tracks, blank weathered sign, wet puddles, reflection probe
	for side3 in [-0.55, 0.55]:
		for i in range(6):
			var tt := box(root, Vector3(11.5 + i * 1.05, 0.025, 4.9 - i * 0.42 + side3), Vector3(1.15, 0.03, 0.30), alpha_mat(Color(0.04, 0.05, 0.05, 0.55)), Vector3(0, 22, 0), false)
			tt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box(root, Vector3(13.15, 0.55, 2.72), Vector3(0.10, 1.1, 0.10), MAT["pole"])
	box(root, Vector3(13.15, 1.28, 2.72), Vector3(1.15, 0.72, 0.06), MAT["planks"], Vector3(0, 14, -3))
	for pp in [Vector3(14.6, 0.035, 0.6), Vector3(19.8, 0.035, -3.4)]:
		var pd2 := cyl(root, pp, 0.85, 0.03, MAT["puddle"], Vector3.ZERO, 24)
		pd2.scale = Vector3(1.6, 1, 0.85)
		pd2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var probe2 := ReflectionProbe.new()
	probe2.position = Vector3(17, 2.2, -0.5)
	probe2.size = Vector3(16, 9, 16)
	probe2.intensity = 0.6
	probe2.max_distance = 30.0
	root.add_child(probe2)
	# SAFE: oil drop, scratches, hard rim spotlight
	sph(panel, Vector3(0.06, -0.42, 0.30), Vector3(0.11, 0.20, 0.06), std(Color(0.05, 0.05, 0.06), 0.08, 0.4))
	for i in range(7):
		box(panel, Vector3(-0.75 + hashf(i, 181) * 1.5, -1.05 + hashf(i, 182) * 2.1, 0.225), Vector3(0.22 + hashf(i, 183) * 0.3, 0.016, 0.012), MAT["steel"], Vector3(0, 0, hashf(i, 184) * 50.0 - 25.0), false)
	var safe_rim := SpotLight3D.new()
	safe_rim.position = Vector3(32.6, 3.1, 1.8)
	safe_rim.light_color = Color(0.92, 0.97, 1.0)
	safe_rim.light_energy = 1.15
	safe_rim.spot_range = 9.0
	safe_rim.spot_angle = 24.0
	root.add_child(safe_rim)
	safe_rim.look_at(Vector3(30.7, 1.6, -1.1), Vector3.UP)

	var soldier_rim := OmniLight3D.new()
	soldier_rim.position = Vector3(0.2, 2.3, 5.2)
	soldier_rim.light_color = Color(1.0, 0.82, 0.58)
	soldier_rim.light_energy = 0.5
	soldier_rim.omni_range = 7.0
	root.add_child(soldier_rim)
	for key in ["s1", "s2", "s3", "s4", "s5", "s6"]:
		make_actor(root, key)
	_update(0.0)
	print("GOLDSBORO_READY tex=", tex.keys())

const CAM_KEYS := [
	[0.0, Vector3(-4.6, 1.45, 9.3), Vector3(0.3, 3.45, -0.8), 54.0],
	[1.8, Vector3(-3.1, 2.15, 8.3), Vector3(0.4, 3.3, -0.8), 52.0],
	[3.8, Vector3(2.2, 2.3, 7.2), Vector3(0.3, 2.9, -0.7), 52.0],
	[5.8, Vector3(3.8, 3.2, 6.2), Vector3(0.4, 3.3, -0.8), 50.0],
	[7.8, Vector3(-3.5, 5.0, 11.5), Vector3(-7.0, 12.2, -15.0), 56.0],
	[10.2, Vector3(-1.0, 5.2, 11.5), Vector3(-1.6, 11.9, -15.0), 56.0],
	[12.2, Vector3(4.5, 5.6, 11.0), Vector3(3.4, 11.5, -15.0), 56.0],
	[13.4, Vector3(8.0, 6.0, 10.0), Vector3(7.2, 10.9, -15.0), 54.0],
	[14.65, Vector3(0.0, 4.6, 16.5), Vector3(0.1, 7.9, -6.0), 58.0],
	[15.9, Vector3(-16.9, 10.1, 7.4), Vector3(-30.7, 3.2, -14.8), 54.0],
	[17.2, Vector3(-16.8, 10.2, 7.6), Vector3(-30.9, 3.6, -15.0), 54.0],
	[18.8, Vector3(-16.6, 9.8, 7.8), Vector3(-30.7, 4.4, -15.0), 54.0],
	[19.25, Vector3(-17.6, 9.2, 6.4), Vector3(-30.6, 4.8, -15.0), 54.0],
	[20.15, Vector3(-7.5, 4.6, 8.6), Vector3(-1.2, 6.6, -2.0), 54.0],
	[20.9, Vector3(-4.9, 3.6, 10.6), Vector3(-1.3, 5.8, -1.6), 54.0],
	[22.2, Vector3(-2.9, 2.0, 10.2), Vector3(-0.1, 2.35, -0.4), 54.0],
	[23.6, Vector3(-4.4, 1.7, 9.4), Vector3(0.4, 2.0, -0.3), 52.0],
	[25.2, Vector3(5.4, 1.35, 7.4), Vector3(-0.7, 2.2, -0.4), 50.0],
	[26.8, Vector3(2.2, 2.8, 4.2), Vector3(0.55, 3.55, -0.7), 46.0],
	[28.4, Vector3(0.6, 3.1, 3.6), Vector3(0.55, 3.55, -0.7), 44.0],
	[29.8, Vector3(6.5, 3.4, 7.5), Vector3(13.0, 5.0, -3.0), 54.0],
	[30.9, Vector3(11.5, 4.0, 7.0), Vector3(17.0, 4.5, -1.5), 52.0],
	[32.4, Vector3(12.9, 3.6, 8.2), Vector3(17.0, 0.7, -1.5), 50.0],
	[34.0, Vector3(14.8, 2.8, 6.0), Vector3(17.0, 0.8, -1.5), 48.0],
	[35.6, Vector3(19.6, 2.0, 5.2), Vector3(17.0, 1.0, -0.6), 50.0],
	[37.6, Vector3(22.5, 2.6, 6.5), Vector3(26.0, 1.8, -3.0), 52.0],
	[39.4, Vector3(23.3, 2.2, 4.7), Vector3(26.35, 1.30, -2.2), 54.0],
	[40.8, Vector3(24.5, 2.2, 3.9), Vector3(26.9, 1.30, -2.7), 50.0],
	[41.6, Vector3(26.1, 2.25, 4.7), Vector3(29.3, 1.8, -1.4), 52.0],
	[42.6, Vector3(26.8, 2.0, 4.8), Vector3(30.15, 1.60, -1.1), 50.0],
	[44.6, Vector3(27.0, 1.95, 4.5), Vector3(30.15, 1.58, -1.1), 50.0],
	[46.8, Vector3(24.0, 3.6, 8.5), Vector3(12.0, 3.2, -2.0), 54.0],
	[48.8, Vector3(8.5, 3.2, 8.8), Vector3(0.3, 3.6, -0.9), 52.0],
	[50.4, Vector3(-3.4, 1.9, 8.6), Vector3(0.35, 3.45, -0.8), 52.0],
	[51.82, Vector3(-4.6, 1.45, 9.3), Vector3(0.3, 3.45, -0.8), 54.0],
]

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
	var u3: float = u2 * u
	var h00 := 2 * u3 - 3 * u2 + 1
	var h10 := u3 - 2 * u2 + u
	var h01 := -2 * u3 + 3 * u2
	var h11 := u3 - u2
	var pos := h00 * p0 + h10 * mp0 + h01 * p1 + h11 * mp1
	var look := h00 * l0 + h10 * ml0 + h01 * l1 + h11 * ml1
	var fov: float = lerpf(CAM_KEYS[i][3], CAM_KEYS[i + 1][3], u * u * (3.0 - 2.0 * u))
	return [pos, look, fov]

func _update(time: float) -> void:
	t = time
	var c := cam_at(time)
	var pos: Vector3 = c[0]
	var look: Vector3 = c[1]
	# never-still sway + shock shake on explode/tick/mud
	var shake := bump(time, EV["explode"], 0.16) * 0.05 + bump(time, EV["tick"], 0.12) * 0.035 + bump(time, EV["mud"], 0.18) * 0.06 + bump(time, EV["locked"], 0.5) * 0.012 + bump(time, EV["switch"], 0.5) * 0.012
	pos += Vector3(sin(time * 0.9) * 0.05, sin(time * 1.25 + 1.0) * 0.04, cos(time * 0.7) * 0.04)
	pos += Vector3(sin(time * 47.0), cos(time * 53.0), 0) * shake
	cam.position = pos
	cam.look_at(look + Vector3(sin(time * 0.6) * 0.05, sin(time * 0.83) * 0.04, 0), Vector3.UP)
	cam.fov = c[2]
	flash_light.light_energy = bump(time, EV["explode"], 0.22) * 1.1 + bump(time, EV["tick"], 0.14) * 0.7 + (bump(time, EV["breakup"], 0.10) + bump(time, EV["breakup"] + 0.20, 0.10) * 0.8 + bump(time, EV["breakup"] + 0.40, 0.12) * 0.6) * 1.15
	flash_light.position = plane.position + Vector3(0, 0.5, 3.0) if plane.visible else Vector3(0, 3.2, 3.0)
	fire_light.light_energy = 0.42 + sin(time * 9.0) * 0.10 + sin(time * 23.0) * 0.06
	# Hiroshima daylight insert: warm day ramps in 14.6-15.6, drains 19.0-20.1;
	# daylight dims as the mushroom grows (16.49 -> 18.37).
	var day_u := clamp01((time - 14.6) / 1.0) * (1.0 - clamp01((time - 19.0) / 1.1))
	day_u = day_u * day_u * (3.0 - 2.0 * day_u)
	var cloud_dim := 1.0 - 0.45 * clamp01((time - EV["x250"]) / maxf(EV["hiroshima"] - EV["x250"], 0.1)) * day_u
	if env_ref:
		env_ref.ambient_light_energy = lerpf(0.95, 1.08, day_u * cloud_dim)
		env_ref.background_energy_multiplier = lerpf(0.34, 0.62, day_u)
		env_ref.fog_light_color = Color(0.16, 0.22, 0.36).lerp(Color(0.60, 0.68, 0.80), day_u)
		env_ref.adjustment_saturation = lerpf(1.06, 1.14, day_u)
	if moon_light:
		moon_light.light_energy = lerpf(0.74, 1.02, day_u * cloud_dim)
		moon_light.light_color = Color(0.72, 0.82, 1.0).lerp(Color(1.0, 0.92, 0.78), day_u)
	for sun2 in city_suns:
		(sun2 as OmniLight3D).light_energy = lerpf(0.22, 0.72, day_u) * cloud_dim
	if sun_disc_mat:
		sun_disc_mat.emission_energy_multiplier = lerpf(0.10, 0.85, day_u) * cloud_dim
	if day_dome_mat:
		day_dome_mat.set_shader_parameter("fade", day_u * 0.98)
	if env_ref:
		env_ref.fog_density = lerpf(0.0016, 0.00045, day_u)
		env_ref.tonemap_exposure = lerpf(0.92, 0.88, day_u)
		env_ref.ambient_light_color = Color(0.42, 0.50, 0.68).lerp(Color(0.95, 0.84, 0.68), day_u)

	# bomb1 sway; parachute-descent replay between parachute..caught
	var sway := sin(time * 0.85) * 2.2
	var desc_u := clamp01((time - EV["parachute"]) / 1.45)
	var descending: bool = time >= EV["parachute"] and time < EV["caught"] + 0.55
	if descending:
		var u := ease_out(desc_u)
		bomb1.position = Vector3(lerpf(-2.1, 0.55, u), lerpf(7.4, 3.55, u) + sin(time * 1.6) * 0.08, lerpf(-2.4, -0.7, u))
		bomb1.rotation_degrees = Vector3(6, -18, lerpf(-8.0, -38.0, u) + sway)
		chute1.position = bomb1.position + Vector3(-0.45, 2.05, -0.3)
		chute1.rotation_degrees = Vector3(4, 0, sway * 1.4)
		chute1.scale = Vector3(1.12, 0.95, 1.12)
	else:
		bomb1.position = Vector3(0.55 + sin(time * 0.85) * 0.05, 3.55 + sin(time * 1.1) * 0.025, -0.7)
		bomb1.rotation_degrees = Vector3(6, -18, -38 + sway)
		chute1.position = Vector3(0.1 + sin(time * 0.7) * 0.04, 5.15, -1.0)
		chute1.rotation_degrees = Vector3(10, 0, 14 + sway * 0.7)
		chute1.scale = Vector3(1.05, 0.82, 1.05)

	# two bombs divergence (one 3D frame, no split-screen): serene chute vs tumbling free-fall
	var div_u := clamp01((time - 13.9) / 1.85)
	var diverging: bool = time >= 13.9 and time < 15.75
	if diverging:
		bomb1.position = Vector3(lerpf(-4.6, -3.2, div_u), lerpf(9.3, 7.7, div_u) + sin(time * 1.5) * 0.07, -6.0)
		bomb1.rotation_degrees = Vector3(4, -14, lerpf(-16.0, -30.0, div_u) + sway)
		chute1.position = bomb1.position + Vector3(-0.4, 2.1, -0.25)
		chute1.rotation_degrees = Vector3(3, 0, sway * 1.2)
		chute1.scale = Vector3(1.12, 0.95, 1.12)
		bomb2.visible = true
		var fall_u: float = pow(div_u, 1.55)
		bomb2.position = Vector3(lerpf(3.0, 4.6, div_u), lerpf(10.6, 4.6, fall_u), -6.2)
		bomb2.rotation_degrees = Vector3(18.0 + div_u * 130.0, 24, -40.0 + div_u * 285.0)
	# NC wreckage/searchlights never intrude into the Japan insert frame
	if wreck_ref:
		wreck_ref.visible = not (time > 14.6 and time < 19.5)
	# torn straps flap, firefly crosses ~3s
	if strap1:
		strap1.rotation_degrees.z = sin(time * 3.1) * 16.0
		strap2.rotation_degrees.z = sin(time * 3.7 + 1.2) * 20.0
	if firefly:
		firefly.visible = time > 2.3 and time < 4.1
		if firefly.visible:
			var fu := (time - 2.3) / 1.8
			firefly.position = Vector3(lerpf(-3.4, 2.8, fu), 2.1 + sin(fu * 9.0) * 0.35, 3.6 - fu * 1.2)
			firefly.scale = Vector3.ONE * 0.11 * (0.8 + maxf(sin(time * 7.0), 0.0) * 0.7)
	# dust motes drift in flashlight beams (soldiers beat)
	for i in range(motes.size()):
		var mo2: MeshInstance3D = motes[i]
		mo2.visible = time > EV["caught"] - 1.0 and time < EV["second"] + 1.0
		if mo2.visible:
			mo2.position.y += sin(time * 0.9 + i * 1.7) * 0.0006
			mo2.position.x += cos(time * 0.6 + i) * 0.0005

	# plane flight + breakup
	var fly_u := clamp01((time - (EV["date"] - 1.2)) / 9.5)
	plane.visible = time >= EV["date"] - 1.4 and time < 16.4
	var brk := clamp01((time - EV["breakup"]) / 2.6)
	plane.position = Vector3(lerpf(-17.0, 15.0, fly_u), 11.9 - fly_u * 1.2 - brk * 1.1 + sin(time * 0.9) * 0.15, -11.8 + fly_u * 1.0)
	plane.rotation_degrees = Vector3(brk * 9.0, -24.0 + brk * 20.0, 2.0 - brk * 24.0)
	if plane_wing:
		plane_wing.position = Vector3(-brk * 1.4, -brk * 2.6, brk * 2.2)
		plane_wing.rotation_degrees = Vector3(brk * 34.0, 0, brk * 22.0)
	if plane_tail:
		plane_tail.position = Vector3(-brk * 2.4, -brk * 1.5, -brk * 1.2)
		plane_tail.rotation_degrees = Vector3(0, brk * 28.0, -brk * 30.0)
	if flash_ball:
		var fb := bump(time, EV["breakup"] + 0.08, 0.30)
		flash_ball.visible = fb > 0.03
		if flash_ball.visible:
			flash_ball.position = plane.position + Vector3(-1.0, 0.2, 0.5)
			var fbs: float = 0.7 + fb * 1.9
			flash_ball.scale = Vector3(fbs, fbs * 0.82, fbs)
	if nav_strobe:
		var strobe_on := plane.visible and fmod(time, 1.1) < 0.07
		nav_strobe.scale = Vector3.ONE * 0.26 * (2.6 if strobe_on else 1.0)
	if beacon:
		beacon.scale = Vector3.ONE * 0.20 * (1.0 + maxf(sin(time * 4.2), 0.0) * 1.1)
	for i in range(debris.size()):
		var d: MeshInstance3D = debris[i]
		var age: float = time - EV["breakup"] - hashf(i, 9) * 0.7
		d.visible = age > 0.0 and age < 5.2
		if d.visible:
			var sx := plane.position.x - 2.0 + hashf(i, 10) * 5.0
			d.position = Vector3(sx + age * (1.2 + hashf(i, 11) * 2.0), plane.position.y - age * age * 0.85 + hashf(i, 12) * 1.5, plane.position.z + hashf(i, 13) * 3.0 - 1.5 + age * (0.3 + hashf(i, 14) * 0.7))
			d.rotation_degrees += Vector3(2.2, 3.1, 1.7)

	for i in range(fire_trail.size()):
		var ft2: MeshInstance3D = fire_trail[i]
		ft2.visible = plane.visible and brk > 0.03 and time < 13.9
		if ft2.visible:
			var back := float(i) * 0.85
			ft2.position = plane.position + Vector3(-2.5 - back, -0.3 - back * 0.22 + sin(time * 7.0 + i) * 0.14, 0.4 + sin(i * 2.3) * 0.5)
			var fs: float = (0.70 - float(i) * 0.035) * (0.7 + brk * 0.6)
			ft2.scale = Vector3(fs, fs * 0.8, fs)
	for i in range(smoke_trail.size()):
		var stm: MeshInstance3D = smoke_trail[i]
		stm.visible = plane.visible and brk > 0.02 and time < 15.6
		if stm.visible:
			var back2 := float(i) * 0.62
			stm.position = plane.position + Vector3(-2.8 - back2, -0.15 - back2 * 0.30 + sin(time * 2.2 + i * 1.3) * 0.22, 0.7 + sin(i * 1.9) * 0.8 + back2 * 0.12)
			var ssz: float = (0.75 + float(i) * 0.22) * (0.55 + brk * 0.85)
			stm.scale = Vector3(ssz, ssz * 0.78, ssz)
	for i in range(engine_fire.size()):
		var ef2: MeshInstance3D = engine_fire[i]
		ef2.visible = plane.visible and brk > 0.04 and time < 14.6
		if ef2.visible:
			ef2.position = plane.position + Vector3(0.4 - brk * 1.2, -0.55 - brk * 1.8, [-3.4, -1.6, 1.8, 3.6][i] + brk * 1.4)
			var esz: float = 0.55 + sin(time * 19.0 + i * 2.4) * 0.18 + brk * 0.5
			ef2.scale = Vector3(esz * 1.5, esz * 0.8, esz)
	for i in range(sparks.size()):
		var sk2: MeshInstance3D = sparks[i]
		var sage: float = time - EV["breakup"] - hashf(i, 201) * 0.35
		sk2.visible = sage > 0.0 and sage < 1.25
		if sk2.visible:
			sk2.position = plane.position + Vector3(-1.5 + hashf(i, 202) * 3.0 + sage * (hashf(i, 203) * 4.0 - 1.0), -sage * sage * 2.6 + hashf(i, 204) * 0.8, hashf(i, 205) * 3.0 - 1.5 + sage * 1.8)
	for i in range(pages.size()):
		var pg2: MeshInstance3D = pages[i]
		var page_age: float = time - EV["breakup"] - 0.15 - hashf(i, 211) * 0.8
		pg2.visible = page_age > 0.0 and page_age < 4.6
		if pg2.visible:
			pg2.position = Vector3(plane.position.x - 3.0 + hashf(i, 212) * 5.0 + page_age * 0.9 + sin(page_age * 2.4 + i) * 0.5, plane.position.y - 0.5 - page_age * 1.55 + sin(page_age * 3.1 + i * 2.0) * 0.30, plane.position.z + hashf(i, 213) * 3.5 - 1.0 + page_age * 1.1)
			pg2.rotation_degrees = Vector3(page_age * 140.0 + i * 40.0, page_age * 95.0, page_age * 60.0)
	# bomb2 free-fall into mud at freefall..mud, then buried tail
	if diverging:
		pass
	elif time < EV["second"]:
		bomb2.visible = false
	elif time < EV["mud"]:
		bomb2.visible = true
		var u2 := clamp01((time - EV["freefall"]) / maxf(EV["mud"] - EV["freefall"], 0.1))
		var uu := u2 * u2
		bomb2.position = Vector3(lerpf(14.8, 17.0, uu), lerpf(10.5, 0.62, uu), lerpf(-3.4, -1.5, uu))
		bomb2.rotation_degrees = Vector3(18, 24, lerpf(-52.0, 57.0, uu))
	else:
		bomb2.visible = true
		bomb2.position = Vector3(17, 0.62, -1.5)
		bomb2.rotation_degrees = Vector3(18, 24, 57)
	for i in range(puffs.size()):
		var pf: MeshInstance3D = puffs[i]
		var age2: float = time - EV["mud"]
		pf.visible = age2 > 0.0 and age2 < 1.5
		if pf.visible:
			var u3: float = age2 / 1.5
			var ang := hashf(i, 35) * TAU
			var droplet: bool = i % 3 == 0
			pf.position = Vector3(17 + cos(ang) * (0.35 + u3 * (2.6 if droplet else 2.1)), 0.5 + u3 * (2.0 if droplet else 1.25) - u3 * u3 * (1.7 if droplet else 0.6), -1.5 + sin(ang) * (0.3 + u3 * 1.6))
			var sc: float = (0.16 + u3 * 0.22) if droplet else (0.45 + u3 * 1.35)
			pf.scale = Vector3(sc, sc * 0.72, sc)
	if dust_ring:
		var dage: float = time - EV["mud"]
		dust_ring.visible = dage > 0.0 and dage < 1.6
		if dust_ring.visible:
			var du: float = dage / 1.6
			var dr: float = 0.8 + ease_out(du) * 3.4
			dust_ring.scale = Vector3(dr, 1.0 - du * 0.5, dr * 0.82)

	# searchlights sweep
	for i in range(search_lights.size()):
		var sp: SpotLight3D = search_lights[i][0]
		var base_t: Vector3 = search_lights[i][2]
		var tgt := base_t + Vector3(sin(time * 0.55 + i * 2.1) * 0.85, sin(time * 0.8 + i) * 0.35, cos(time * 0.5 + i * 1.7) * 0.5)
		sp.look_at(tgt, Vector3.UP)
		var cone: MeshInstance3D = search_cones[i][0]
		var src: Vector3 = search_cones[i][1] + Vector3(0, 1.1, 0)
		var mid := (src + tgt) * 0.5
		var d := (tgt - src).normalized()
		var cbasis := Basis(Quaternion(Vector3.UP, d)).scaled(Vector3(1.0, src.distance_to(tgt) / 11.0, 1.0))
		cone.transform = Transform3D(cbasis, mid)
	# smoke drift, flag wave, star twinkle
	for i in range(smoke.size()):
		var sm: MeshInstance3D = smoke[i]
		var ph := fmod(time * 0.14 + i * 0.1, 1.0)
		sm.position = Vector3(-9.6 + ph * 1.7, 5.6 + ph * 3.4, -15.2 + sin(time * 0.7 + i) * 0.15)
		var ss := 0.4 + ph * 1.15
		sm.scale = Vector3(ss, ss * 0.8, ss)
	if flag_cloth:
		flag_cloth.rotation_degrees.y = sin(time * 1.7) * 9.0
		flag_cloth.rotation_degrees.z = sin(time * 2.3) * 3.0
	# document pop + switch glow pulse on locked/final
	if doc_paper:
		var dp := 1.0 + bump(time, EV["document"], 0.18) * 0.10
		doc_paper.scale = Vector3.ONE * dp
	if switch_lever:
		# lever trembles toward ARM on tick/button but stays SAFE
		var tremble := bump(time, EV["tick"], 0.3) * 3.5 + bump(time, EV["button"], 0.3) * 4.5 + bump(time, EV["switch"], 0.45) * 4.0 + bump(time, EV["locked"], 0.45) * 3.0
		switch_lever.rotation_degrees.z = sin(time * 31.0) * tremble * 0.35
	if safe_plate_mat:
		safe_plate_mat.emission_energy_multiplier = 0.85 + bump(time, EV["locked"], 0.5) * 1.1 + bump(time, EV["final_switch"], 0.5) * 1.1 + sin(time * 2.2) * 0.08
	if arm_mat:
		arm_mat.emission_energy_multiplier = 0.42 + (sin(time * 2.6) * 0.5 + 0.5) * 0.38 + bump(time, EV["tick"], 0.3) * 0.8 + bump(time, EV["button"], 0.3) * 0.8
	if safe_glow:
		safe_glow.light_energy = 0.10 + bump(time, EV["locked"], 0.6) * 0.75 + bump(time, EV["final_switch"], 0.6) * 0.75

	# Hiroshima scale: small cloud on 250, giant silhouette grows on هيروشيما
	if cloud_small:
		var cu := clamp01((time - EV["x250"]) / 1.6)
		cloud_small.visible = time >= EV["x250"] - 0.3 and time < EV["disaster"] + 0.6
		var cs2: float = 0.22 + ease_out(cu) * 0.72
		cloud_small.scale = Vector3(cs2, cs2 * 0.9, cs2)
		cloud_small.position.y = 0.4 + cu * 1.1
	if cloud_big:
		var bu := clamp01((time - EV["hiroshima"]) / 1.8)
		cloud_big.visible = time >= EV["x250"] + 0.4 and time < EV["disaster"] + 0.9
		var cb2: float = 0.9 + ease_out(bu) * 3.9
		cloud_big.scale = Vector3(cb2, cb2 * 0.88, cb2)
		cloud_big.position.y = 0.2 + bu * 2.6

	# police tape pops in on «الحكومة مانعة» (literal word-event), flutters
	if tape_group:
		tape_group.visible = time >= EV["gov"] - 0.25 and time < EV["years"] + 1.2
		if tape_group.visible:
			var tp := 1.0 + bump(time, EV["gov"], 0.22) * 0.04
			tape_group.scale = Vector3(tp, 1.0 + sin(time * 5.5) * 0.008, tp)

	# ---- soldiers ACTING (Glimmer beats, Harbor-filtered; no lip movement) ----
	var close_u := clamp01((time - EV["caught"]) / 1.2) * (1.0 - clamp01((time - EV["strongest"]) / 1.0))
	# reaction pops on key words; freeze (bob=0) at tick; step-back at explode/tick
	var pop1 := 1.0 + bump(time, EV["tree"], 0.22) * 0.07 + bump(time, EV["explode"], 0.22) * 0.09 + bump(time, EV["discover"], 0.25) * 0.08 + bump(time, EV["tick"], 0.18) * 0.06
	var back1 := bump(time, EV["explode"], 0.5) * 0.35 + bump(time, EV["tick"], 0.6) * 0.22
	var freeze: bool = absf(time - EV["tick"]) < 0.45
	# MOVING acting (indal 2026-12-22: like Palmer — walk through scene,
	# gestures in motion, varied soldier setups; pose by distance/stride)
	# s1: hook shocked -> steps toward bomb pointing at discover -> freeze at
	# tick -> walks back left in shock as second-bomb beat starts
	var s1_step := seg_u(time, EV["discover"] - 0.6, EV["discover"] + 0.9)
	var s1_retreat := seg_u(time, EV["tick"] + 0.7, EV["second"] + 0.4)
	var s1x := lerpf(-1.75, -1.05, s1_step) - s1_retreat * 1.5 - back1
	var s1z := lerpf(0.15, 2.35, close_u) + s1_retreat * 0.5
	var s1pose := "soldier_shocked"
	if s1_retreat > 0.02 and s1_retreat < 0.98:
		s1pose = walk_pose(s1_retreat * 1.5)
	elif s1_step > 0.02 and s1_step < 0.98 and time > EV["caught"]:
		s1pose = walk_pose(s1_step * 0.9)
	elif time > EV["tree"] + 0.7 and time < EV["explode"] - 0.4:
		s1pose = "soldier_point_up"
	elif time > EV["discover"] + 0.9 and time < EV["second"]:
		s1pose = "soldier_point_up"
	elif time > EV["second"] and time < EV["strongest"]:
		s1pose = "soldier_point_up"
	elif time > EV["strongest"] + 1.2:
		s1pose = "soldier_point_up"
	var s1_walking: bool = s1pose.begins_with("soldier_walk")
	place("s1", s1pose, Vector3(s1x, 0, s1z), s1_retreat > 0.02 and s1_retreat < 0.98,
		absf(sin(time * 9.0)) * 0.035 if s1_walking else (0.0 if freeze else idle(time, 0.4) + bump(time, EV["discover"], 0.2) * 0.05), pop1,
		time < EV["second"] + 0.6 or time > EV["strongest"], -3.0 if freeze else bump(time, EV["explode"], 0.3) * -6.0, 1.10, lerpf(0.94, 1.16, close_u))
	# s2: walks in from right with flashlight -> kneels to inspect at discover
	# -> stands shocked at tick -> walks out right
	var s2_in := seg_u(time, EV["caught"] - 0.4, EV["soldiers"] + 0.25)
	var s2_out := seg_u(time, EV["tick"] + 0.8, EV["second"] + 0.5)
	var s2x := lerpf(4.6, 1.95, s2_in) + s2_out * 2.2 + back1 * 0.7
	var s2z := lerpf(3.4, 2.45, s2_in) + s2_out * 0.4
	if time < EV["caught"] - 0.4:
		s2x = 1.95
		s2z = lerpf(0.0, 2.45, close_u)
	var s2pose := "soldier_shocked"
	if s2_out > 0.02 and s2_out < 0.98:
		s2pose = walk_pose(s2_out * 2.2)
	elif s2_in > 0.02 and s2_in < 0.98 and time > EV["caught"] - 0.4:
		s2pose = walk_pose(s2_in * 3.0)
	elif time > EV["discover"] + 0.35 and not freeze and time < EV["tick"] + 0.8:
		s2pose = "soldier_kneel_inspect"
	var s2_walking: bool = s2pose.begins_with("soldier_walk")
	place("s2", s2pose, Vector3(s2x, 0, s2z), not s2_walking,
		absf(sin(time * 9.0 + 1.0)) * 0.035 if s2_walking else (0.0 if freeze else idle(time, 1.7)), 1.0 + bump(time, EV["discover"], 0.25) * 0.06 + bump(time, EV["tick"], 0.18) * 0.07,
		time < EV["second"] + 0.6 or time > EV["strongest"], 3.0 if freeze else 0.0, 1.0, lerpf(0.92, 1.22, close_u))
	# s3: walks in left -> crosses foreground to right pointing -> shocked tick
	var walk_u := clamp01((time - EV["soldiers"] + 2.4) / 2.8)
	var s3_cross := seg_u(time, EV["discover"] + 1.2, EV["tick"] + 0.6)
	var s3x := lerpf(-5.2, -2.85, ease_out(walk_u)) + s3_cross * 4.6
	var s3z := 3.3 - s3_cross * 0.7
	var s3pose := "soldier_stand"
	if s3_cross > 0.02 and s3_cross < 0.98:
		s3pose = walk_pose(s3_cross * 4.6)
	elif walk_u > 0.02 and walk_u < 0.98:
		s3pose = walk_pose(walk_u * 2.35)
	elif time > EV["tick"] - 0.3 and time < EV["second"]:
		s3pose = "soldier_shocked"
	elif time > EV["discover"]:
		s3pose = "soldier_point_up"
	var s3_walking: bool = s3pose.begins_with("soldier_walk")
	place("s3", s3pose, Vector3(s3x, 0, s3z), false, absf(sin(time * 9.0 + 2.0)) * 0.035 if s3_walking else (0.0 if freeze else idle(time, 2.9)),
		1.0 + bump(time, EV["tick"], 0.18) * 0.06, time > EV["caught"] - 2.2 and (time < EV["second"] + 0.6 or time > EV["strongest"]), 0.0, 0.97, 1.05)
	# s4 crater guard: walks arc around crater rim -> stops at police tape,
	# points at «الحكومة مانعة», shocked at mud
	var s4_arc := seg_u(time, EV["mud"] + 0.8, EV["gov"] - 0.2)
	var s4_ang := lerpf(0.55, 1.25, s4_arc)
	var s4x := 17.0 + cos(s4_ang) * 4.35
	var s4z := -1.5 + sin(s4_ang) * 3.55
	if time < EV["mud"] + 0.8:
		s4x = 18.35 + bump(time, EV["mud"], 0.5) * 0.4
		s4z = 2.15
	var s4pose := "soldier_stand"
	if s4_arc > 0.02 and s4_arc < 0.98:
		s4pose = walk_pose(s4_arc * 3.2)
	elif time > EV["gov"] - 0.2 and time < EV["years"]:
		s4pose = "soldier_point_up"
	elif time > EV["mud"] - 0.2 and time < EV["mud"] + 2.4:
		s4pose = "soldier_shocked"
	var s4_walking: bool = s4pose.begins_with("soldier_walk")
	place("s4", s4pose, Vector3(s4x, 0, s4z), s4_walking, absf(sin(time * 9.0 + 3.0)) * 0.035 if s4_walking else idle(time, 4.1),
		1.0 + bump(time, EV["mud"], 0.22) * 0.09 + bump(time, EV["gov"], 0.22) * 0.07, time > EV["second"] - 1.0 and time < EV["years"] + 1.0,
		bump(time, EV["mud"], 0.3) * -7.0, 0.95, 1.06)
	# official s5: walks to desk -> points at secret -> steps back shocked at
	# switch -> walks toward switch, grave point at locked
	var s5_in := seg_u(time, EV["years"] - 0.6, EV["document"] + 0.5)
	var s5_back := seg_u(time, EV["switch"] - 0.2, EV["switch"] + 0.9)
	var s5_fwd := seg_u(time, EV["locked"] - 0.4, EV["locked"] + 1.1)
	var s5x := lerpf(24.2, 26.15, s5_in) - s5_back * 0.55 + s5_fwd * 0.85
	var s5z := lerpf(0.6, -1.30, s5_in) + s5_back * 0.35 - s5_fwd * 0.25
	var s5pose := "soldier_stand"
	if s5_fwd > 0.02 and s5_fwd < 0.98:
		s5pose = walk_pose(s5_fwd * 0.9)
	elif s5_back > 0.02 and s5_back < 0.98:
		s5pose = walk_pose(s5_back * 0.65)
	elif s5_in > 0.02 and s5_in < 0.98:
		s5pose = walk_pose(s5_in * 2.7)
	elif time > EV["secret"] and time < EV["switch"] - 0.3:
		s5pose = "soldier_point_up"
	elif time > EV["switch"] - 0.3 and time < EV["locked"] + 0.6:
		s5pose = "soldier_shocked"
	elif time > EV["locked"] + 0.6:
		s5pose = "soldier_point_up"
	var s5_walking: bool = s5pose.begins_with("soldier_walk")
	place("s5", s5pose, Vector3(s5x, 0, s5z), s5_back > 0.02 and s5_back < 0.98,
		absf(sin(time * 8.0 + 4.0)) * 0.03 if s5_walking else idle(time, 5.3) * (0.4 if time > EV["secret"] else 1.0),
		1.0 + bump(time, EV["secret"], 0.25) * 0.05 + bump(time, EV["locked"], 0.3) * 0.06,
		time > EV["years"] - 0.8 and time < EV["strongest"], 2.0, 1.08, 1.26)
	# s6 field watcher: walks across field during plane beat, points up
	var s6_walk := seg_u(time, EV["date"] + 0.4, EV["breakup"] + 1.6)
	var s6x := lerpf(-17.5, -13.8, s6_walk)
	var s6pose := "soldier_point_up"
	if s6_walk > 0.02 and s6_walk < 0.98 and not (time > EV["breakup"] - 0.2 and time < EV["breakup"] + 1.2):
		s6pose = walk_pose(s6_walk * 3.7)
	elif time > EV["breakup"] - 0.2 and time < EV["breakup"] + 2.0:
		s6pose = "soldier_shocked"
	var s6_walking: bool = s6pose.begins_with("soldier_walk")
	place("s6", s6pose, Vector3(s6x, 0, -1.6 + s6_walk * 0.8), not s6_walking, absf(sin(time * 9.0 + 5.0)) * 0.035 if s6_walking else idle(time, 6.2), 1.0 + bump(time, EV["breakup"], 0.22) * 0.08,
		time > EV["date"] and time < EV["disaster"] + 0.8)

func _process(delta: float) -> void:
	frames += 1
	if range_from >= 0:
		_update(float(range_frame) / 30.0 * (DUR / 44.0)) # fit existing 1320f/44s workflow; plate time-stretched locally
		range_frame += 1
		if range_frame >= range_to:
			get_tree().quit()
		return
	if still_at >= 0.0:
		var cur: float = still_list[still_idx] if still_list.size() > 0 else still_at
		_update(cur)
		if frames >= 3:
			var img := get_viewport().get_texture().get_image()
			var out := still_out % still_idx if still_list.size() > 0 else still_out
			img.save_png(out)
			print("STILL_SAVED ", out, " ", img.get_size())
			still_idx += 1
			frames = 0
			if still_list.size() == 0 or still_idx >= still_list.size():
				get_tree().quit()
		return
	t += delta
	_update(t)
	if t >= DUR + 0.05:
		get_tree().quit()
