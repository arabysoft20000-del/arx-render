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
var city_group: Node3D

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
	m.normal_scale = 0.55
	m.roughness = 0.96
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
		beam(g, Vector3(0, y0, 0), tip, 0.075 if hero else 0.05, bark, 7)
		beam(g, tip, tip + Vector3(cos(ang + 0.6) * reach * 0.45, h * 0.12, sin(ang + 0.6) * reach * 0.45), 0.04, bark, 6)
	var blobs := 17 if hero else 11
	for i in range(blobs):
		var ang := hashf(seed + 3, i) * TAU
		var rr := h * (0.10 + hashf(seed + 4, i) * 0.30)
		var p := Vector3(cos(ang) * rr, h * (0.78 + hashf(seed + 5, i) * 0.34), sin(ang) * rr)
		var s := h * (0.26 + hashf(seed + 6, i) * 0.17)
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
	# rivets
	for i in range(10):
		var ang := TAU * i / 10.0
		sph(g, Vector3(0.55, cos(ang) * 0.45, sin(ang) * 0.45), Vector3(0.07, 0.07, 0.07), MAT["steel"])
	g.scale = Vector3.ONE * scale_f
	return g

func make_chute(parent: Node3D) -> Node3D:
	var g := Node3D.new()
	parent.add_child(g)
	# canopy: flattened sphere shell look + scalloped rim spheres
	var can := sph(g, Vector3(0, 0.55, 0), Vector3(3.4, 1.5, 3.4), MAT["chute"])
	can.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for i in range(12):
		var ang := TAU * i / 12.0
		sph(g, Vector3(cos(ang) * 1.62, 0.28, sin(ang) * 1.62), Vector3(0.62, 0.5, 0.62), MAT["chute"] if i % 2 == 0 else MAT["chute2"])
		beam(g, Vector3(cos(ang) * 1.55, 0.30, sin(ang) * 1.55), Vector3(0, -1.55, 0), 0.016, MAT["rope"], 5)
	return g

func make_plane(parent: Node3D) -> Node3D:
	var g := Node3D.new()
	parent.add_child(g)
	cyl(g, Vector3.ZERO, 0.85, 11.0, MAT["plane_body"], Vector3(0, 0, 90), 20)
	sph(g, Vector3(5.6, 0, 0), Vector3(1.8, 1.66, 1.66), MAT["plane_body"])
	box(g, Vector3(4.6, 0.55, 0), Vector3(1.7, 0.55, 1.15), MAT["glass"], Vector3.ZERO, false)
	plane_wing = Node3D.new()
	g.add_child(plane_wing)
	box(plane_wing, Vector3(0.4, -0.25, 0), Vector3(2.6, 0.22, 13.5), MAT["plane_wing"], Vector3(0, -7, 0))
	for wz in [-4.6, -2.2, 2.2, 4.6]:
		cyl(plane_wing, Vector3(1.15, -0.62, wz), 0.34, 1.5, MAT["plane_body"], Vector3(0, 0, 90), 14)
		cyl(plane_wing, Vector3(1.95, -0.62, wz), 0.30, 0.12, MAT["steel"], Vector3(0, 0, 90), 14)
	plane_tail = Node3D.new()
	g.add_child(plane_tail)
	box(plane_tail, Vector3(-5.2, 0.9, 0), Vector3(1.9, 2.6, 0.22), MAT["plane_wing"], Vector3(0, 0, 14))
	box(plane_tail, Vector3(-5.3, 0.15, 0), Vector3(1.7, 0.2, 4.6), MAT["plane_wing"])
	# nav lights
	sph(g, Vector3(0.4, -0.2, 6.8), Vector3(0.22, 0.22, 0.22), MAT["nav_red"])
	sph(g, Vector3(0.4, -0.2, -6.8), Vector3(0.22, 0.22, 0.22), MAT["nav_green"])
	sph(g, Vector3(-6.0, 0.3, 0), Vector3(0.2, 0.2, 0.2), MAT["bulb"])
	return g

func searchlight(parent: Node3D, pos: Vector3, target: Vector3) -> void:
	var g := Node3D.new()
	g.position = pos
	parent.add_child(g)
	box(g, Vector3(0, 0.35, 0), Vector3(0.9, 0.7, 0.9), MAT["olive"])
	cyl(g, Vector3(0, 0.95, 0), 0.42, 0.55, MAT["steel"], Vector3(55, 0, 0), 18, 0.34)
	sph(g, Vector3(0, 1.12, 0.22), Vector3(0.66, 0.66, 0.3), MAT["bulb"])
	var cone := cyl(g, Vector3.ZERO, 0.30, 11.0, alpha_mat(Color(1.0, 0.92, 0.70, 0.16)), Vector3.ZERO, 20, 2.1)
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mid := (target - pos) * 0.5 + Vector3(0, 0.6, 0)
	cone.position = mid - pos
	var d := (target - pos).normalized()
	cone.transform = Transform3D(Basis(Quaternion(Vector3.UP, -d)), mid)
	cone.position = mid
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
	box(g, Vector3(0, h * 0.42, w * 0.44), Vector3(w * 0.34, h * 0.62, 0.06), MAT["door"], Vector3.ZERO, false)
	for wx in [-w * 0.30, w * 0.30]:
		box(g, Vector3(wx, h * 0.62, w * 0.44), Vector3(w * 0.26, h * 0.34, 0.05), MAT["window_warm"], Vector3.ZERO, false)

func mushroom(parent: Node3D, pos: Vector3, scale_f: float, mat: Material) -> Node3D:
	var g := Node3D.new()
	g.position = pos
	parent.add_child(g)
	cyl(g, Vector3(0, 1.6, 0), 0.55, 3.2, mat, Vector3.ZERO, 14, 0.95)
	sph(g, Vector3(0, 3.6, 0), Vector3(3.6, 1.9, 3.6), mat)
	sph(g, Vector3(-1.1, 3.25, 0.3), Vector3(2.2, 1.4, 2.2), mat)
	sph(g, Vector3(1.15, 3.3, -0.25), Vector3(2.3, 1.45, 2.3), mat)
	sph(g, Vector3(0, 4.35, 0), Vector3(2.4, 1.5, 2.4), mat)
	g.scale = Vector3.ONE * scale_f
	return g

func build_city(parent: Node3D) -> void:
	city_group = Node3D.new()
	city_group.position = Vector3(-31, 0, -13)
	city_group.rotation_degrees.y = 18
	parent.add_child(city_group)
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
	box(city_group, Vector3(0, 0.03, 1.6), Vector3(28, 0.06, 1.7), MAT["road"], Vector3.ZERO, false)
	box(city_group, Vector3(-3.5, 0.03, -2.5), Vector3(1.7, 0.06, 11), MAT["road"], Vector3.ZERO, false)
	box(city_group, Vector3(4.5, 0.03, -2.5), Vector3(1.7, 0.06, 11), MAT["road"], Vector3.ZERO, false)
	# wooden houses rows
	var walls: Array = [MAT["house_wall"], MAT["planks"], MAT["canvas_wall"]]
	for i in range(26):
		var row := i / 9
		var col := i % 9
		var hx := -11.5 + col * 2.85 + hashf(i, 111) * 0.7
		var hz := -0.6 - row * 3.1 + hashf(i, 112) * 0.5
		if absf(hx + 3.5) < 1.5 or absf(hx - 4.5) < 1.5:
			continue
		jp_house(city_group, Vector3(hx, 0, hz), 1.9 + hashf(i, 113) * 0.7, 1.5 + hashf(i, 114) * 1.1, hashf(i, 115) * 14.0 - 7.0, walls[i % 3])
	# dome building silhouette (exhibition hall-like) by the river
	var dome := Node3D.new()
	dome.position = Vector3(-6.8, 0, 1.9)
	city_group.add_child(dome)
	box(dome, Vector3(0, 1.15, 0), Vector3(3.4, 2.3, 2.6), MAT["stone"])
	for wx in [-1.15, -0.4, 0.4, 1.15]:
		box(dome, Vector3(wx, 1.25, 1.33), Vector3(0.5, 1.5, 0.06), MAT["window_dim"], Vector3.ZERO, false)
	cyl(dome, Vector3(0, 2.55, 0), 1.05, 0.55, MAT["stone"], Vector3.ZERO, 18)
	sph(dome, Vector3(0, 3.25, 0), Vector3(2.25, 1.65, 2.25), MAT["dome_top"])
	cyl(dome, Vector3(0, 4.25, 0), 0.09, 0.65, MAT["steel"], Vector3.ZERO, 8)
	# pagoda-ish tower + utility poles + lanterns along street
	var pag := Node3D.new()
	pag.position = Vector3(8.6, 0, -3.4)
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
	cloud_small = mushroom(city_group, Vector3(-1.5, 0.4, -8.5), 0.55, MAT["cloud_smoke"])
	cloud_big = mushroom(city_group, Vector3(3.5, 0.2, -13.5), 0.2, MAT["cloud_big"])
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
		for k in meta.keys():
			var img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/chars/" + k + ".png"))
			if img:
				img.generate_mipmaps()
				tex[k] = ImageTexture.create_from_image(img)

	MAT["ground"] = pbr("aerial_sand", Vector2(26, 18), Color(0.24, 0.30, 0.20))
	MAT["mud"] = pbr("aerial_sand", Vector2(3, 3), Color(0.34, 0.26, 0.19))
	MAT["road"] = pbr("aerial_sand", Vector2(14, 2), Color(0.42, 0.36, 0.28))
	MAT["planks"] = pbr("weathered_brown_planks", Vector2(1.2, 1.2), Color(0.72, 0.62, 0.50))
	MAT["planks_dark"] = pbr("weathered_brown_planks", Vector2(1.0, 1.0), Color(0.48, 0.40, 0.33))
	MAT["house_wall"] = pbr("weathered_brown_planks", Vector2(3, 1.6), Color(0.78, 0.74, 0.66))
	MAT["barn_red"] = pbr("weathered_brown_planks", Vector2(3, 1.8), Color(0.62, 0.30, 0.24))
	MAT["bark"] = std(Color(0.30, 0.22, 0.16), 0.98)
	MAT["leaf"] = std(Color(0.11, 0.22, 0.13), 0.95)
	MAT["leaf2"] = std(Color(0.15, 0.28, 0.16), 0.95)
	MAT["roof"] = std(Color(0.24, 0.22, 0.24), 0.92)
	MAT["brick"] = std(Color(0.48, 0.28, 0.22), 0.95)
	MAT["trim"] = std(Color(0.85, 0.82, 0.74), 0.85)
	MAT["door"] = std(Color(0.32, 0.20, 0.14), 0.9)
	MAT["pole"] = std(Color(0.34, 0.26, 0.18), 0.95)
	MAT["rope"] = std(Color(0.72, 0.64, 0.50), 0.98)
	MAT["olive"] = std(Color(0.32, 0.38, 0.24), 0.72, 0.25)
	MAT["canvas_olive"] = std(Color(0.40, 0.44, 0.30), 0.95)
	MAT["tire"] = std(Color(0.08, 0.08, 0.09), 0.95)
	MAT["hub"] = std(Color(0.45, 0.46, 0.42), 0.5, 0.6)
	MAT["glass"] = std(Color(0.35, 0.48, 0.58), 0.18, 0.4)
	MAT["steel"] = std(Color(0.55, 0.58, 0.60), 0.38, 0.8)
	MAT["silo"] = std(Color(0.62, 0.64, 0.63), 0.55, 0.55)
	MAT["silo_top"] = std(Color(0.48, 0.50, 0.50), 0.6, 0.5)
	MAT["bomb_body"] = std(Color(0.42, 0.46, 0.38), 0.42, 0.55)
	MAT["bomb_band"] = std(Color(0.78, 0.62, 0.20), 0.45, 0.4)
	MAT["bomb_fin"] = std(Color(0.36, 0.40, 0.33), 0.5, 0.5)
	MAT["chute"] = std(Color(0.88, 0.84, 0.74), 0.95)
	MAT["chute2"] = std(Color(0.72, 0.66, 0.54), 0.95)
	MAT["plane_body"] = std(Color(0.72, 0.76, 0.78), 0.38, 0.7)
	MAT["plane_wing"] = std(Color(0.50, 0.54, 0.56), 0.45, 0.65)
	MAT["window_warm"] = emissive(Color(1.0, 0.72, 0.38), 0.85)
	MAT["window_dim"] = emissive(Color(0.85, 0.62, 0.34), 0.35)
	MAT["bulb"] = emissive(Color(1.0, 0.86, 0.58), 1.15)
	MAT["nav_red"] = emissive(Color(1.0, 0.16, 0.12), 1.4)
	MAT["nav_green"] = emissive(Color(0.2, 1.0, 0.45), 1.2)
	MAT["paper"] = std(Color(0.93, 0.90, 0.82), 0.9)
	MAT["cabinet"] = std(Color(0.38, 0.42, 0.40), 0.55, 0.5)
	MAT["desk"] = pbr("weathered_brown_planks", Vector2(1.6, 0.8), Color(0.55, 0.42, 0.30))
	MAT["red_stamp"] = std(Color(0.72, 0.16, 0.14), 0.7)
	MAT["hay"] = std(Color(0.72, 0.58, 0.32), 0.98)
	MAT["puddle"] = std(Color(0.16, 0.24, 0.36), 0.08, 0.65)
	MAT["rock"] = std(Color(0.42, 0.42, 0.40), 0.95)
	MAT["safe_green"] = emissive(Color(0.25, 0.85, 0.42), 0.9)
	MAT["arm_red"] = emissive(Color(0.9, 0.22, 0.16), 0.45)
	MAT["tile_roof"] = std(Color(0.20, 0.23, 0.28), 0.85)
	MAT["canvas_wall"] = std(Color(0.80, 0.74, 0.62), 0.95)
	MAT["stone"] = std(Color(0.58, 0.56, 0.50), 0.92)
	MAT["dome_top"] = std(Color(0.30, 0.48, 0.44), 0.5, 0.45)
	MAT["river"] = std(Color(0.12, 0.22, 0.34), 0.10, 0.6)
	MAT["lantern_warm"] = emissive(Color(1.0, 0.66, 0.34), 0.9)
	MAT["cloud_smoke"] = alpha_mat(Color(0.62, 0.60, 0.58, 0.88))
	MAT["cloud_big"] = alpha_mat(Color(0.30, 0.28, 0.30, 0.92))

	# ---- soft night environment (readable, calm) ----
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_m := ProceduralSkyMaterial.new()
	sky_m.sky_top_color = Color(0.03, 0.06, 0.16)
	sky_m.sky_horizon_color = Color(0.13, 0.19, 0.32)
	sky_m.ground_bottom_color = Color(0.05, 0.07, 0.10)
	sky_m.ground_horizon_color = Color(0.16, 0.20, 0.28)
	sky_m.sun_angle_max = 8.0
	sky_m.sky_curve = 0.28
	sky_m.sky_energy_multiplier = 0.85
	sky_mat = sky_m
	sky.sky_material = sky_m
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.background_energy_multiplier = 0.85
	env_ref = env
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.50, 0.68)
	env.ambient_light_energy = 0.66
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.94
	env.fog_enabled = true
	env.fog_light_color = Color(0.30, 0.38, 0.52)
	env.fog_density = 0.0016
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.06
	env.adjustment_contrast = 1.03
	we.environment = env
	add_child(we)
	moon_light = DirectionalLight3D.new()
	moon_light.rotation_degrees = Vector3(-48, -35, 0)
	moon_light.light_color = Color(0.72, 0.82, 1.0)
	moon_light.light_energy = 0.85
	moon_light.shadow_enabled = true
	moon_light.shadow_opacity = 0.62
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

	var root := Node3D.new()
	add_child(root)

	# ground + road + puddles
	box(root, Vector3(6, -0.26, -4), Vector3(150, 0.5, 90), MAT["ground"], Vector3.ZERO, false)
	box(root, Vector3(4, 0.015, 6.5), Vector3(90, 0.05, 3.4), MAT["road"], Vector3(0, -4, 0), false)
	for i in range(9):
		var px := -24.0 + hashf(i, 51) * 40.0
		var pz := -6.0 + hashf(i, 52) * 13.0
		var pd := cyl(root, Vector3(px, 0.03, pz), 0.7 + hashf(i, 53) * 0.9, 0.03, MAT["puddle"], Vector3.ZERO, 22)
		pd.scale = Vector3(1.5, 1, 0.8)
		pd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# grass tufts + rocks scatter
	for i in range(260):
		var x := -34.0 + hashf(i, 61) * 84.0
		var z := -18.0 + hashf(i, 62) * 30.0
		if absf(z - 6.5) < 2.2:
			continue
		var s := 0.16 + hashf(i, 63) * 0.30
		var tuft := sph(root, Vector3(x, s * 0.45, z), Vector3(s * 1.6, s, s * 1.6), MAT["leaf2"] if i % 3 else MAT["leaf"])
		tuft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in range(46):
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
	sph(root, Vector3(26, 24, -58), Vector3(4.6, 4.6, 1.2), emissive(Color(0.92, 0.94, 0.98), 0.75))
	sph(root, Vector3(25.2, 24.5, -57.6), Vector3(0.7, 0.7, 0.4), std(Color(0.78, 0.80, 0.86), 0.9))

	# hero tree + background trees
	tree(root, Vector3(0, 0, -1.2), 7.6, 11, true)
	tree(root, Vector3(-9.5, 0, -7.5), 6.2, 21)
	tree(root, Vector3(8.5, 0, -9.0), 6.8, 31)
	tree(root, Vector3(-20, 0, -11), 7.4, 41)
	tree(root, Vector3(21, 0, -12), 7.0, 51)
	tree(root, Vector3(33, 0, -8), 6.4, 61)
	tree(root, Vector3(-30, 0, -6), 6.0, 71)
	tree(root, Vector3(14.5, 0, 3.5), 5.4, 81)
	tree(root, Vector3(-14.5, 0, 4.5), 5.8, 91)
	for i in range(12):
		tree(root, Vector3(-44.0 + i * 8.5 + hashf(i, 95) * 3.0, 0, -24.0 - hashf(i, 96) * 6.0), 7.5 + hashf(i, 97) * 2.5, 100 + i)

	house(root, Vector3(-11.5, 0, -14.5), 14)
	barn(root, Vector3(13.5, 0, -16.5), -12)
	build_city(root)
	truck(root, Vector3(-6.8, 0, 4.6), 168)
	truck(root, Vector3(10.5, 0, 5.2), 195)
	# hay bales, crates, barrels
	for p in [Vector3(-4.5, 0.55, -5.5), Vector3(6.2, 0.55, -4.2), Vector3(19.5, 0.55, -6.5), Vector3(-18.5, 0.55, -3.5)]:
		cyl(root, p, 0.55, 1.05, MAT["hay"], Vector3(90, 0, 20), 18)
	crate(root, Vector3(3.4, 0, 2.6), 0.85, 18)
	crate(root, Vector3(4.3, 0, 2.2), 0.65, -12)
	crate(root, Vector3(3.7, 0.85, 2.45), 0.6, 30)
	for p in [Vector3(-3.6, 0.45, 2.8), Vector3(-4.35, 0.45, 2.4), Vector3(22.5, 0.45, 1.5)]:
		cyl(root, p, 0.34, 0.9, MAT["olive"], Vector3.ZERO, 16)
		cyl(root, p + Vector3(0, 0.28, 0), 0.355, 0.08, MAT["steel"], Vector3.ZERO, 16)
	fence_run(root, Vector3(-16, 0, 1.8), Vector3(-5.2, 0, 0.6))
	fence_run(root, Vector3(5.4, 0, 0.8), Vector3(12.5, 0, 1.6))
	fence_run(root, Vector3(-16, 0, -8.5), Vector3(-6.0, 0, -9.5))
	# chimney smoke
	for i in range(10):
		var sm := sph(root, Vector3(-9.6, 5.6 + i * 0.35, -15.2), Vector3.ONE * (0.4 + i * 0.09), alpha_mat(Color(0.75, 0.80, 0.88, 0.20)))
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
	plane.scale = Vector3.ONE * 1.12
	plane.position = Vector3(-26, 14.5, -20)
	plane.rotation_degrees = Vector3(0, 8, 2)
	for i in range(14):
		var d := box(root, Vector3(-30, 13, -20), Vector3(0.5 + hashf(i, 5) * 0.9, 0.12, 0.4 + hashf(i, 6) * 0.7), MAT["plane_wing"], Vector3(hashf(i, 7) * 90.0, hashf(i, 8) * 90.0, 0))
		d.visible = false
		debris.append(d)

	# wreckage on ground left
	var wreck := Node3D.new()
	wreck.position = Vector3(-19, 0, -4.5)
	wreck.rotation_degrees.y = 32
	root.add_child(wreck)
	cyl(wreck, Vector3(0, 0.85, 0), 0.85, 6.5, MAT["plane_body"], Vector3(0, 0, 96), 18)
	box(wreck, Vector3(1.2, 0.35, 1.8), Vector3(2.4, 0.2, 5.5), MAT["plane_wing"], Vector3(6, -18, 4))
	box(wreck, Vector3(-3.4, 1.5, 0), Vector3(1.7, 2.7, 0.22), MAT["plane_wing"], Vector3(0, 0, 24))
	for i in range(12):
		box(wreck, Vector3(-3.5 + hashf(i, 15) * 8.0, 0.18, -2.5 + hashf(i, 16) * 5.0), Vector3(0.5 + hashf(i, 17), 0.14, 0.4 + hashf(i, 18) * 0.8), MAT["plane_wing"], Vector3(hashf(i, 19) * 30.0, hashf(i, 20) * 120.0, 0))
	fire_light = OmniLight3D.new()
	fire_light.position = Vector3(-19, 1.4, -4.2)
	fire_light.light_color = Color(1.0, 0.55, 0.28)
	fire_light.light_energy = 0.5
	fire_light.omni_range = 9.0
	root.add_child(fire_light)
	for i in range(7):
		sph(root, Vector3(-19.6 + hashf(i, 25) * 1.6, 0.55 + hashf(i, 26) * 0.7, -4.6 + hashf(i, 27) * 0.9), Vector3(0.5, 0.85, 0.5), emissive(Color(1.0, 0.52, 0.20), 0.85))

	# crater + bomb2 (right zone x=17)
	var crater := cyl(root, Vector3(17, 0.06, -1.5), 2.6, 0.14, MAT["mud"], Vector3.ZERO, 30)
	crater.scale = Vector3(1.25, 1, 0.9)
	crater.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in range(22):
		var ang := TAU * i / 22.0
		var rr := 2.7 + hashf(i, 31) * 0.7
		var s := 0.35 + hashf(i, 32) * 0.55
		sph(root, Vector3(17 + cos(ang) * rr * 1.2, s * 0.32, -1.5 + sin(ang) * rr * 0.85), Vector3(s * 1.8, s, s * 1.5), MAT["mud"], Vector3(0, hashf(i, 33) * 90.0, 0))
	bomb2 = make_bomb(root, 0.95)
	bomb2.position = Vector3(17, 0.55, -1.5)
	bomb2.rotation_degrees = Vector3(18, 24, 68)
	# no-dig fence + sign board around crater
	fence_run(root, Vector3(12.8, 0, 1.9), Vector3(21.2, 0, 1.9))
	fence_run(root, Vector3(12.8, 0, 1.9), Vector3(12.8, 0, -4.6))
	fence_run(root, Vector3(21.2, 0, 1.9), Vector3(21.2, 0, -4.6))
	box(root, Vector3(17, 1.05, 2.05), Vector3(1.7, 0.95, 0.08), MAT["paper"])
	box(root, Vector3(17, 1.32, 2.11), Vector3(1.7, 0.34, 0.04), MAT["red_stamp"], Vector3.ZERO, false)
	box(root, Vector3(16.35, 0.35, 2.0), Vector3(0.1, 0.75, 0.1), MAT["pole"])
	box(root, Vector3(17.65, 0.35, 2.0), Vector3(0.1, 0.75, 0.1), MAT["pole"])
	# mud splash puffs
	for i in range(18):
		var pf := sph(root, Vector3(17, 0.6, -1.5), Vector3.ONE * 0.4, alpha_mat(Color(0.45, 0.36, 0.26, 0.55)))
		pf.visible = false
		puffs.append(pf)

	# document / archive zone x=27 (desk under shelter, cabinets, wall)
	var doc := Node3D.new()
	doc.position = Vector3(27, 0, -3.5)
	doc.rotation_degrees.y = -8
	root.add_child(doc)
	box(doc, Vector3(0, 2.5, -2.2), Vector3(7.5, 5.0, 0.35), MAT["house_wall"])
	box(doc, Vector3(0, 5.15, -0.6), Vector3(8.0, 0.22, 4.2), MAT["roof"], Vector3(7, 0, 0))
	for sx in [-3.4, 3.4]:
		cyl(doc, Vector3(sx, 2.45, 1.2), 0.09, 4.9, MAT["pole"], Vector3.ZERO, 9)
	for i in range(3):
		var cx := -2.7 + i * 1.15
		box(doc, Vector3(cx, 1.15, -1.75), Vector3(1.0, 2.3, 0.55), MAT["cabinet"])
		for dr in range(4):
			box(doc, Vector3(cx, 0.45 + dr * 0.52, -1.44), Vector3(0.82, 0.40, 0.05), MAT["steel"], Vector3.ZERO, false)
			box(doc, Vector3(cx, 0.45 + dr * 0.52, -1.40), Vector3(0.34, 0.07, 0.04), MAT["pole"], Vector3.ZERO, false)
	for i in range(6):
		box(doc, Vector3(1.2 + (i % 3) * 1.05, 3.4 - (i / 3) * 1.25, -1.98), Vector3(0.85, 1.1, 0.04), MAT["paper"], Vector3(0, 0, hashf(i, 41) * 6.0 - 3.0), false)
		box(doc, Vector3(1.2 + (i % 3) * 1.05, 3.72 - (i / 3) * 1.25, -1.95), Vector3(0.6, 0.16, 0.03), MAT["red_stamp"], Vector3.ZERO, false)
	# desk + paper + lamp
	box(doc, Vector3(0.4, 0.92, 0.2), Vector3(3.4, 0.16, 1.6), MAT["desk"])
	for lx in [-1.1, 1.9]:
		for lz in [-0.4, 0.8]:
			box(doc, Vector3(lx, 0.44, lz), Vector3(0.14, 0.88, 0.14), MAT["pole"])
	doc_paper = Node3D.new()
	doc_paper.position = Vector3(0.25, 1.03, 0.25)
	doc_paper.rotation_degrees = Vector3(-4, -14, 0)
	doc.add_child(doc_paper)
	box(doc_paper, Vector3.ZERO, Vector3(1.25, 0.035, 1.65), MAT["paper"])
	for i in range(6):
		box(doc_paper, Vector3(-0.08, 0.035, -0.55 + i * 0.2), Vector3(0.85 - hashf(i, 43) * 0.25, 0.015, 0.07), std(Color(0.30, 0.30, 0.34), 0.9), Vector3.ZERO, false)
	var stamp := cyl(doc_paper, Vector3(0.28, 0.05, 0.52), 0.30, 0.03, MAT["red_stamp"], Vector3.ZERO, 24)
	stamp.scale = Vector3(1.35, 1, 0.8)
	cyl(doc, Vector3(1.75, 1.25, -0.25), 0.06, 0.55, MAT["steel"], Vector3(0, 0, -18), 9)
	cyl(doc, Vector3(1.62, 1.58, -0.25), 0.30, 0.34, MAT["olive"], Vector3.ZERO, 16, 0.16)
	sph(doc, Vector3(1.62, 1.46, -0.25), Vector3(0.30, 0.30, 0.30), MAT["bulb"])
	var dl := OmniLight3D.new()
	dl.position = Vector3(1.5, 1.7, 0.1)
	dl.light_color = Color(1.0, 0.76, 0.46)
	dl.light_energy = 0.65
	dl.omni_range = 6.5
	doc.add_child(dl)
	crate(doc, Vector3(-2.2, 0, 0.9), 0.8, 14)
	crate(doc, Vector3(2.6, 0, 0.8), 0.7, -20)

	# SAFE switch macro panel (see-inside signature device) beside desk
	var panel := Node3D.new()
	panel.position = Vector3(31.3, 1.55, -2.4)
	panel.rotation_degrees = Vector3(-6, -24, 0)
	root.add_child(panel)
	box(panel, Vector3.ZERO, Vector3(2.1, 2.7, 0.32), MAT["cabinet"])
	box(panel, Vector3(0, 0, 0.18), Vector3(1.85, 2.45, 0.06), std(Color(0.20, 0.23, 0.22), 0.5, 0.5), Vector3.ZERO, false)
	safe_plate_mat = MAT["safe_green"]
	box(panel, Vector3(-0.48, 0.78, 0.24), Vector3(0.78, 0.52, 0.05), safe_plate_mat, Vector3.ZERO, false)
	box(panel, Vector3(0.48, 0.78, 0.24), Vector3(0.78, 0.52, 0.05), MAT["arm_red"], Vector3.ZERO, false)
	cyl(panel, Vector3(0, 0.05, 0.26), 0.34, 0.16, MAT["steel"], Vector3(90, 0, 0), 22)
	switch_lever = Node3D.new()
	switch_lever.position = Vector3(0, 0.05, 0.34)
	panel.add_child(switch_lever)
	beam(switch_lever, Vector3.ZERO, Vector3(-0.42, 0.62, 0.10), 0.075, MAT["steel"], 10)
	sph(switch_lever, Vector3(-0.46, 0.68, 0.12), Vector3(0.34, 0.34, 0.34), MAT["red_stamp"])
	for sx in [-0.85, 0.85]:
		for sy in [-1.12, 1.12]:
			cyl(panel, Vector3(sx, sy, 0.24), 0.07, 0.06, MAT["steel"], Vector3(90, 0, 0), 10)
	box(panel, Vector3(0, -0.85, 0.24), Vector3(1.35, 0.30, 0.04), MAT["paper"], Vector3.ZERO, false)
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

	for key in ["s1", "s2", "s3", "s4", "s5", "s6"]:
		make_actor(root, key)
	_update(0.0)
	print("GOLDSBORO_READY tex=", tex.keys())

const CAM_KEYS := [
	[0.0, Vector3(-4.2, 2.4, 8.6), Vector3(0.3, 2.9, -0.8), 54.0],
	[1.8, Vector3(-2.6, 2.7, 7.4), Vector3(0.4, 3.1, -0.8), 52.0],
	[3.8, Vector3(2.2, 2.3, 7.2), Vector3(0.3, 2.9, -0.7), 52.0],
	[5.8, Vector3(3.8, 3.2, 6.2), Vector3(0.4, 3.3, -0.8), 50.0],
	[7.8, Vector3(-2.0, 3.4, 9.5), Vector3(-7.0, 10.5, -13.0), 54.0],
	[10.2, Vector3(0.5, 4.4, 8.0), Vector3(-1.0, 11.8, -14.0), 52.0],
	[12.2, Vector3(3.0, 4.8, 7.0), Vector3(3.0, 11.2, -14.0), 50.0],
	[14.8, Vector3(-19.0, 7.5, 2.0), Vector3(-31.0, 2.6, -14.0), 54.0],
	[17.2, Vector3(-23.0, 6.0, -1.0), Vector3(-32.0, 4.2, -16.0), 52.0],
	[19.4, Vector3(-6.5, 3.0, 7.6), Vector3(0.2, 4.6, -1.0), 52.0],
	[20.8, Vector3(-2.6, 3.6, 6.4), Vector3(0.2, 6.2, -1.0), 50.0],
	[22.2, Vector3(-0.8, 3.0, 5.8), Vector3(0.4, 4.4, -0.9), 50.0],
	[23.6, Vector3(1.8, 2.0, 6.2), Vector3(0.2, 2.6, -0.6), 52.0],
	[25.2, Vector3(3.4, 1.7, 5.2), Vector3(0.0, 2.4, -0.5), 50.0],
	[26.8, Vector3(2.2, 2.8, 4.2), Vector3(0.55, 3.55, -0.7), 46.0],
	[28.4, Vector3(0.6, 3.1, 3.6), Vector3(0.55, 3.55, -0.7), 44.0],
	[29.8, Vector3(6.5, 3.4, 7.5), Vector3(13.0, 5.0, -3.0), 54.0],
	[30.9, Vector3(11.5, 4.0, 7.0), Vector3(17.0, 4.5, -1.5), 52.0],
	[32.4, Vector3(13.8, 2.4, 5.6), Vector3(17.0, 1.0, -1.5), 50.0],
	[34.0, Vector3(15.2, 1.8, 4.6), Vector3(17.0, 0.8, -1.5), 48.0],
	[35.6, Vector3(19.6, 2.0, 5.2), Vector3(17.0, 1.0, -0.6), 50.0],
	[37.6, Vector3(22.5, 2.6, 6.5), Vector3(26.0, 1.8, -3.0), 52.0],
	[39.4, Vector3(24.2, 2.7, 4.4), Vector3(27.2, 1.35, -3.3), 50.0],
	[40.8, Vector3(25.6, 2.3, 3.2), Vector3(27.3, 1.15, -3.2), 46.0],
	[42.6, Vector3(27.8, 2.2, 3.4), Vector3(31.1, 1.8, -2.4), 48.0],
	[44.6, Vector3(28.9, 2.0, 1.6), Vector3(31.3, 1.8, -2.4), 44.0],
	[46.8, Vector3(24.0, 3.6, 8.5), Vector3(12.0, 3.2, -2.0), 54.0],
	[48.8, Vector3(8.5, 3.2, 8.8), Vector3(0.3, 3.6, -0.9), 52.0],
	[50.4, Vector3(3.6, 2.8, 6.4), Vector3(0.4, 3.5, -0.8), 50.0],
	[51.82, Vector3(-1.6, 2.7, 5.6), Vector3(0.4, 3.5, -0.8), 50.0],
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
	var shake := bump(time, EV["explode"], 0.16) * 0.05 + bump(time, EV["tick"], 0.12) * 0.035 + bump(time, EV["mud"], 0.18) * 0.06
	pos += Vector3(sin(time * 0.9) * 0.05, sin(time * 1.25 + 1.0) * 0.04, cos(time * 0.7) * 0.04)
	pos += Vector3(sin(time * 47.0), cos(time * 53.0), 0) * shake
	cam.position = pos
	cam.look_at(look + Vector3(sin(time * 0.6) * 0.05, sin(time * 0.83) * 0.04, 0), Vector3.UP)
	cam.fov = c[2]
	flash_light.light_energy = bump(time, EV["explode"], 0.22) * 1.1 + bump(time, EV["tick"], 0.14) * 0.7
	fire_light.light_energy = 0.42 + sin(time * 9.0) * 0.10 + sin(time * 23.0) * 0.06

	# bomb1 sway; parachute-descent replay between parachute..caught
	var sway := sin(time * 0.85) * 2.2
	var desc_u := clamp01((time - EV["disaster"]) / maxf(EV["caught"] - EV["disaster"], 0.1))
	var descending: bool = time >= EV["disaster"] and time < EV["caught"] + 0.4
	if descending:
		var u := ease_out(desc_u)
		bomb1.position = Vector3(lerpf(-2.6, 0.55, u), lerpf(8.6, 3.55, u) + sin(time * 1.6) * 0.08, lerpf(-2.6, -0.7, u))
		bomb1.rotation_degrees = Vector3(6, -18, lerpf(-8.0, -38.0, u) + sway)
		chute1.position = bomb1.position + Vector3(-0.45, 1.75, -0.3)
		chute1.rotation_degrees = Vector3(4, 0, sway * 1.4)
		chute1.scale = Vector3(1.12, 0.95, 1.12)
	else:
		bomb1.position = Vector3(0.55 + sin(time * 0.85) * 0.05, 3.55 + sin(time * 1.1) * 0.025, -0.7)
		bomb1.rotation_degrees = Vector3(6, -18, -38 + sway)
		chute1.position = Vector3(0.1 + sin(time * 0.7) * 0.04, 5.15, -1.0)
		chute1.rotation_degrees = Vector3(10, 0, 14 + sway * 0.7)
		chute1.scale = Vector3(1.05, 0.82, 1.05)

	# plane flight + breakup
	var fly_u := clamp01((time - (EV["date"] - 1.2)) / 9.5)
	plane.visible = time >= EV["date"] - 1.4 and time < EV["disaster"] + 1.2
	plane.position = Vector3(lerpf(-24.0, 22.0, fly_u), 13.2 - fly_u * 2.2 + sin(time * 0.9) * 0.18, -15.0 + fly_u * 2.0)
	var brk := clamp01((time - EV["breakup"]) / 2.6)
	plane.rotation_degrees = Vector3(brk * 9.0, 8.0 + brk * 16.0, 2.0 - brk * 26.0)
	if plane_wing:
		plane_wing.position = Vector3(-brk * 1.4, -brk * 2.6, brk * 2.2)
		plane_wing.rotation_degrees = Vector3(brk * 34.0, 0, brk * 22.0)
	if plane_tail:
		plane_tail.position = Vector3(-brk * 2.4, -brk * 1.5, -brk * 1.2)
		plane_tail.rotation_degrees = Vector3(0, brk * 28.0, -brk * 30.0)
	for i in range(debris.size()):
		var d: MeshInstance3D = debris[i]
		var age: float = time - EV["breakup"] - hashf(i, 9) * 0.7
		d.visible = age > 0.0 and age < 5.2
		if d.visible:
			var sx := plane.position.x - 2.0 + hashf(i, 10) * 5.0
			d.position = Vector3(sx + age * (1.2 + hashf(i, 11) * 2.0), plane.position.y - age * age * 0.85 + hashf(i, 12) * 1.5, -19.0 + hashf(i, 13) * 4.0)
			d.rotation_degrees += Vector3(2.2, 3.1, 1.7)

	# bomb2 free-fall into mud at freefall..mud, then buried tail
	if time < EV["second"]:
		bomb2.visible = false
	elif time < EV["mud"]:
		bomb2.visible = true
		var u2 := clamp01((time - EV["freefall"]) / maxf(EV["mud"] - EV["freefall"], 0.1))
		var uu := u2 * u2
		bomb2.position = Vector3(lerpf(14.8, 17.0, uu), lerpf(10.5, 0.55, uu), lerpf(-3.4, -1.5, uu))
		bomb2.rotation_degrees = Vector3(18, 24, lerpf(-52.0, 68.0, uu))
	else:
		bomb2.visible = true
		bomb2.position = Vector3(17, 0.55, -1.5)
		bomb2.rotation_degrees = Vector3(18, 24, 68)
	for i in range(puffs.size()):
		var pf: MeshInstance3D = puffs[i]
		var age2: float = time - EV["mud"]
		pf.visible = age2 > 0.0 and age2 < 0.95
		if pf.visible:
			var u3: float = age2 / 0.95
			var ang := hashf(i, 35) * TAU
			pf.position = Vector3(17 + cos(ang) * (0.4 + u3 * 1.9), 0.55 + u3 * 1.15 - u3 * u3 * 0.55, -1.5 + sin(ang) * (0.3 + u3 * 1.3))
			var sc: float = 0.35 + u3 * 0.85
			pf.scale = Vector3(sc, sc * 0.75, sc)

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
		cone.transform = Transform3D(Basis(Quaternion(Vector3.UP, -d)), mid)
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
		var tremble := bump(time, EV["tick"], 0.3) * 3.5 + bump(time, EV["button"], 0.3) * 4.5
		switch_lever.rotation_degrees.z = sin(time * 31.0) * tremble * 0.35
	if safe_plate_mat:
		safe_plate_mat.emission_energy_multiplier = 0.85 + bump(time, EV["locked"], 0.5) * 0.9 + bump(time, EV["final_switch"], 0.5) * 0.9 + sin(time * 2.2) * 0.08

	# Hiroshima scale: small cloud on 250, giant silhouette grows on هيروشيما
	if cloud_small:
		var cu := clamp01((time - EV["x250"]) / 1.6)
		cloud_small.visible = time >= EV["x250"] - 0.3 and time < EV["disaster"] + 0.6
		cloud_small.scale = Vector3.ONE * (0.18 + ease_out(cu) * 0.42)
		cloud_small.position.y = 0.4 + cu * 1.1
	if cloud_big:
		var bu := clamp01((time - EV["hiroshima"]) / 1.8)
		cloud_big.visible = time >= EV["hiroshima"] - 0.2 and time < EV["disaster"] + 0.8
		cloud_big.scale = Vector3.ONE * (0.25 + ease_out(bu) * 2.15)
		cloud_big.position.y = 0.2 + bu * 2.6

	# ---- soldiers (drawn 2.5D, grounded, no lip movement) ----
	var hook_shock: bool = time < EV["date"]
	place("s1", "soldier_shocked" if (hook_shock or (time > EV["discover"] and time < EV["second"])) else "soldier_point_up",
		Vector3(-1.85, 0, 1.15), false, idle(time, 0.4), 1.0, time < EV["second"] or time > EV["strongest"])
	place("s2", "soldier_kneel_inspect" if time > EV["soldiers"] else "soldier_stand",
		Vector3(2.05, 0, 0.95), true, idle(time, 1.7), 1.0, time < EV["second"] or time > EV["strongest"])
	# s3 walks in from truck during soldiers beat
	var walk_u := clamp01((time - EV["soldiers"] + 1.6) / 3.4)
	var s3x := lerpf(-5.4, -0.7, ease_out(walk_u))
	var s3pose := "soldier_stand"
	if walk_u > 0.02 and walk_u < 0.98:
		s3pose = "soldier_walk1" if int(walk_u * 14.0) % 2 == 0 else "soldier_walk2"
	elif time > EV["discover"]:
		s3pose = "soldier_shocked"
	place("s3", s3pose, Vector3(s3x, 0, 2.15), false, absf(sin(walk_u * 22.0)) * 0.03 if walk_u < 0.98 else idle(time, 2.9),
		1.0, time > EV["caught"] - 2.2 and (time < EV["second"] or time > EV["strongest"]))
	# s4 guards crater, s5 at document desk, s6 wreckage observer
	place("s4", "soldier_shocked" if (time > EV["mud"] and time < EV["mud"] + 2.2) else "soldier_stand",
		Vector3(14.35, 0, 0.65), false, idle(time, 4.1), 1.0, time > EV["second"] - 1.0 and time < EV["years"] + 1.0)
	place("s5", "soldier_kneel_inspect" if time > EV["document"] else "soldier_stand",
		Vector3(25.55, 0, -1.55), false, idle(time, 5.3), 1.0, time > EV["years"] - 0.8 and time < EV["strongest"])
	place("s6", "soldier_point_up", Vector3(-15.8, 0, -1.6), true, idle(time, 6.2), 1.0,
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
