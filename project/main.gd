extends Node3D
# Microwave rebuild FROM SCRATCH (indal 2026-12-22 18:47).
# ENTIRE environment built at once as one connected set: full kitchen +
# window + door + exterior street + grounded 30-floor building.
# Camera travels INSIDE the built space through openings only (door/window
# sightlines), never through a wall. Character like Tideframe frame:
# big round white head, simple expressive face, stick arms/legs NO sleeves,
# outfit on torso only, grounded shoes, skeleton joints, planted feet.

var from_frame := 0
var to_frame := 1320
var frame := 0
var cam: Camera3D
var hero: Dictionary
var resident: Dictionary
var fridge_door: Node3D
var mw_door: Node3D
var mw_glow: OmniLight3D
var mw_food: Node3D
var bowl: Node3D
var steam: Array = []
var waves: Array = []
var lower_windows: Array = []
var upper_windows: Array = []
var sun: DirectionalLight3D

const FPS := 30.0
const DUR := 44.0

func mat(c: Color, rough := 0.85, metal := 0.0, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m

func pbr(name: String, tint: Color, rough := 0.9, uv := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough
	m.uv1_scale = Vector3(uv, uv, uv)
	var base := "res://assets/pbr/" + name
	if ResourceLoader.exists(base + "_diff_2k.jpg"):
		m.albedo_texture = load(base + "_diff_2k.jpg")
	if ResourceLoader.exists(base + "_nor_gl_2k.jpg"):
		m.normal_enabled = true
		m.normal_texture = load(base + "_nor_gl_2k.jpg")
	if ResourceLoader.exists(base + "_rough_2k.jpg"):
		m.roughness_texture = load(base + "_rough_2k.jpg")
	return m

func box(parent: Node, pos: Vector3, size: Vector3, material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	b.material = material
	mi.mesh = b
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func cyl(parent: Node, pos: Vector3, r: float, h: float, material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 24
	c.material = material
	mi.mesh = c
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func sph(parent: Node, pos: Vector3, r: float, material: Material, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 24
	s.rings = 16
	s.material = material
	mi.mesh = s
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)
	return mi

func torus(parent: Node, pos: Vector3, inner: float, outer: float, material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 32
	t.ring_segments = 12
	t.material = material
	mi.mesh = t
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func model(parent: Node, path: String, pos: Vector3, scl: float, roty := 0.0) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var sc: PackedScene = load(path)
	if sc == null:
		return null
	var n: Node3D = sc.instantiate()
	n.position = pos
	n.scale = Vector3.ONE * scl
	n.rotation.y = roty
	parent.add_child(n)
	return n

func omni(parent: Node, pos: Vector3, c: Color, energy: float, range_: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = c
	l.light_energy = energy
	l.omni_range = range_
	l.shadow_enabled = false
	parent.add_child(l)
	return l

# ---------- character: Tideframe-like, skeleton joints, stick limbs ----------
func limb(parent: Node, pos: Vector3, length: float, r: float, material: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	parent.add_child(pivot)
	cyl(pivot, Vector3(0, -length * 0.5, 0), r, length, material)
	return pivot

func build_character(shirt: Color, apron: Color, hair_c: Color, glasses: bool) -> Dictionary:
	var root := Node3D.new()
	var skin := mat(Color(0.98, 0.96, 0.93), 0.55)
	var ink := mat(Color(0.08, 0.08, 0.10), 0.6)
	var shadow_m := mat(Color(0, 0, 0, 0.35), 1.0)
	shadow_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sh := cyl(root, Vector3(0, 0.012, 0), 0.34, 0.012, shadow_m)
	sh.scale = Vector3(1, 1, 0.75)
	# legs: hip pivots, thigh+shin+shoe (skeleton)
	var legs := {}
	for side in ["l", "r"]:
		var sx := -0.13 if side == "l" else 0.13
		var hip := limb(root, Vector3(sx, 0.78, 0), 0.38, 0.035, ink)
		var knee := limb(hip, Vector3(0, -0.38, 0), 0.36, 0.032, ink)
		sph(knee, Vector3(0, -0.38, 0.07), 0.085, ink, Vector3(1.0, 0.55, 1.7))
		legs[side] = [hip, knee]
	# torso: outfit ONLY here
	var torso := Node3D.new()
	torso.position = Vector3(0, 0.78, 0)
	root.add_child(torso)
	# torso outfit: tapered capsule (Tideframe-like), NOT an egg
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.31
	cap.height = 0.86
	cap.radial_segments = 24
	cap.rings = 12
	cap.material = mat(shirt, 0.75)
	body.mesh = cap
	body.position = Vector3(0, 0.36, 0)
	body.scale = Vector3(1.02, 1.0, 0.68)
	body.name = "body"
	torso.add_child(body)
	# apron panel with straps, pocket, buttons, stitching strip
	box(torso, Vector3(0, 0.30, 0.20), Vector3(0.44, 0.56, 0.045), pbr("denim_fabric", apron, 0.95, 2.0))
	box(torso, Vector3(-0.15, 0.62, 0.17), Vector3(0.07, 0.22, 0.04), mat(apron.darkened(0.12), 0.95), Vector3(0, 0, 0.18))
	box(torso, Vector3(0.15, 0.62, 0.17), Vector3(0.07, 0.22, 0.04), mat(apron.darkened(0.12), 0.95), Vector3(0, 0, -0.18))
	box(torso, Vector3(0, 0.14, 0.235), Vector3(0.26, 0.17, 0.03), mat(apron.darkened(0.18), 0.95))
	box(torso, Vector3(0, 0.14, 0.255), Vector3(0.26, 0.025, 0.012), mat(Color(0.92, 0.78, 0.45), 0.8))
	for by in [0.52, 0.42, 0.32]:
		sph(torso, Vector3(0.19, by, 0.225), 0.022, mat(Color(0.95, 0.80, 0.42), 0.4, 0.3))
	box(torso, Vector3(0, 0.03, 0.10), Vector3(0.50, 0.07, 0.34), mat(shirt.darkened(0.25), 0.85))
	# scarf collar (torus lies horizontal by default)
	torus(torso, Vector3(0, 0.72, 0), 0.14, 0.21, mat(Color(0.78, 0.20, 0.16), 0.85))
	box(torso, Vector3(0.10, 0.52, 0.20), Vector3(0.13, 0.30, 0.04), mat(Color(0.78, 0.20, 0.16), 0.85), Vector3(0, 0, 0.12))
	# arms: shoulder+elbow stick, NO sleeves
	var arms := {}
	for side in ["l", "r"]:
		var sx := -0.33 if side == "l" else 0.33
		var shoulder := limb(torso, Vector3(sx, 0.58, 0), 0.34, 0.032, ink)
		var elbow := limb(shoulder, Vector3(0, -0.34, 0), 0.32, 0.03, ink)
		sph(elbow, Vector3(0, -0.34, 0), 0.065, ink)
		arms[side] = [shoulder, elbow]
	# big round white head
	var head := Node3D.new()
	head.position = Vector3(0, 0.78, 0)
	torso.add_child(head)
	sph(head, Vector3(0, 0.34, 0), 0.40, skin, Vector3(1.0, 0.96, 0.92))
	# hair only top/back/sides, face fully clear; rust cap like Tideframe frame
	sph(head, Vector3(0, 0.58, -0.14), 0.37, mat(hair_c, 0.9), Vector3(1.02, 0.62, 0.92))
	sph(head, Vector3(-0.34, 0.42, -0.02), 0.14, mat(hair_c, 0.9), Vector3(0.7, 1.1, 0.9))
	sph(head, Vector3(0.34, 0.42, -0.02), 0.14, mat(hair_c, 0.9), Vector3(0.7, 1.1, 0.9))
	var capm := mat(Color(0.82, 0.24, 0.16), 0.8)
	sph(head, Vector3(0, 0.66, -0.05), 0.36, capm, Vector3(1.04, 0.52, 0.98))
	cyl(head, Vector3(0, 0.60, 0.10), 0.37, 0.07, capm.darkened(0.15))
	sph(head, Vector3(0, 0.84, -0.05), 0.09, capm)
	sph(head, Vector3(-0.24, 0.56, 0.24), 0.11, mat(hair_c, 0.9))
	sph(head, Vector3(0.24, 0.56, 0.24), 0.11, mat(hair_c, 0.9))
	var eye_l := sph(head, Vector3(-0.14, 0.36, 0.355), 0.045, ink, Vector3(0.8, 1.25, 0.5))
	var eye_r := sph(head, Vector3(0.14, 0.36, 0.355), 0.045, ink, Vector3(0.8, 1.25, 0.5))
	sph(head, Vector3(-0.125, 0.40, 0.39), 0.014, mat(Color.WHITE, 0.3, 0, 0.6))
	sph(head, Vector3(0.155, 0.40, 0.39), 0.014, mat(Color.WHITE, 0.3, 0, 0.6))
	var brow_l := box(head, Vector3(-0.14, 0.50, 0.36), Vector3(0.13, 0.025, 0.02), mat(hair_c, 0.9))
	var brow_r := box(head, Vector3(0.14, 0.50, 0.36), Vector3(0.13, 0.025, 0.02), mat(hair_c, 0.9))
	sph(head, Vector3(0, 0.27, 0.38), 0.035, mat(Color(0.92, 0.80, 0.72), 0.6))
	var mouth := sph(head, Vector3(0, 0.14, 0.36), 0.045, ink, Vector3(1.1, 0.45, 0.4))
	sph(head, Vector3(-0.26, 0.22, 0.30), 0.055, mat(Color(0.96, 0.62, 0.55, 0.8), 0.8), Vector3(1, 0.7, 0.4))
	sph(head, Vector3(0.26, 0.22, 0.30), 0.055, mat(Color(0.96, 0.62, 0.55, 0.8), 0.8), Vector3(1, 0.7, 0.4))
	if glasses:
		torus(head, Vector3(-0.14, 0.37, 0.38), 0.085, 0.105, ink, Vector3(PI / 2, 0, 0))
		torus(head, Vector3(0.14, 0.37, 0.38), 0.085, 0.105, ink, Vector3(PI / 2, 0, 0))
		box(head, Vector3(0, 0.40, 0.38), Vector3(0.10, 0.02, 0.02), ink)
	return {"root": root, "torso": torso, "head": head, "arms": arms, "legs": legs,
		"eye_l": eye_l, "eye_r": eye_r, "brow_l": brow_l, "brow_r": brow_r, "mouth": mouth}

func pose(c: Dictionary, sh_l: Vector3, el_l: float, sh_r: Vector3, el_r: float,
		hip_l: float, knee_l: float, hip_r: float, knee_r: float, lean := 0.0, head_tilt := 0.0) -> void:
	c.arms.l[0].rotation = sh_l
	c.arms.l[1].rotation.x = el_l
	c.arms.r[0].rotation = sh_r
	c.arms.r[1].rotation.x = el_r
	c.legs.l[0].rotation.x = hip_l
	c.legs.l[1].rotation.x = knee_l
	c.legs.r[0].rotation.x = hip_r
	c.legs.r[1].rotation.x = knee_r
	c.torso.rotation.x = lean
	c.head.rotation.z = head_tilt

func face(c: Dictionary, mouth_open: float, brow: float, blink: float) -> void:
	c.mouth.scale = Vector3(1.1, 0.45 + mouth_open * 1.6, 0.4)
	c.brow_l.rotation.z = brow
	c.brow_r.rotation.z = -brow
	c.brow_l.position.y = 0.50 + absf(brow) * 0.06
	c.brow_r.position.y = 0.50 + absf(brow) * 0.06
	var es := 1.25 * (1.0 - blink * 0.9)
	c.eye_l.scale = Vector3(0.8, es, 0.5)
	c.eye_r.scale = Vector3(0.8, es, 0.5)

# ---------- complete environment, built once ----------
func build_environment() -> void:
	var wall_m := pbr("painted_plaster_wall", Color(0.93, 0.88, 0.80), 0.95, 2.0)
	var wall2_m := pbr("yellow_plaster", Color(0.88, 0.80, 0.68), 0.95, 2.0)
	var floor_m := pbr("weathered_brown_planks", Color(0.72, 0.58, 0.44), 0.8, 3.0)
	var cab_m := mat(Color(0.30, 0.52, 0.48), 0.6)
	var cab2_m := mat(Color(0.24, 0.44, 0.41), 0.6)
	var counter_m := pbr("dark_paneled_wood", Color(0.55, 0.42, 0.32), 0.55, 2.0)
	var steel := mat(Color(0.72, 0.75, 0.78), 0.35, 0.85)
	var dark := mat(Color(0.12, 0.12, 0.14), 0.6)
	var white := mat(Color(0.96, 0.96, 0.94), 0.5)
	# kitchen floor + rug
	box(self, Vector3(0, -0.05, 0), Vector3(6.6, 0.1, 6.6), floor_m)
	box(self, Vector3(0.2, 0.012, 0.4), Vector3(3.4, 0.025, 2.4), mat(Color(0.55, 0.30, 0.26), 1.0))
	box(self, Vector3(0.2, 0.02, 0.4), Vector3(3.0, 0.012, 2.0), mat(Color(0.72, 0.55, 0.38), 1.0))
	# back wall z=-3 with real window opening x[0.5,2.5] y[1.05,2.55]
	box(self, Vector3(-1.4, 1.55, -3.0), Vector3(3.8, 3.1, 0.18), wall_m)
	box(self, Vector3(2.9, 1.55, -3.0), Vector3(0.8, 3.1, 0.18), wall_m)
	box(self, Vector3(1.5, 0.52, -3.0), Vector3(2.0, 1.05, 0.18), wall_m)
	box(self, Vector3(1.5, 2.82, -3.0), Vector3(2.0, 0.56, 0.18), wall_m)
	# window frame + mullions + sill + curtains
	var frame_m := mat(Color(0.92, 0.90, 0.86), 0.6)
	box(self, Vector3(1.5, 2.57, -3.0), Vector3(2.1, 0.08, 0.24), frame_m)
	box(self, Vector3(1.5, 1.03, -2.95), Vector3(2.2, 0.07, 0.34), frame_m)
	box(self, Vector3(0.48, 1.8, -3.0), Vector3(0.08, 1.58, 0.24), frame_m)
	box(self, Vector3(2.52, 1.8, -3.0), Vector3(0.08, 1.58, 0.24), frame_m)
	box(self, Vector3(1.5, 1.8, -3.02), Vector3(0.05, 1.5, 0.08), frame_m)
	box(self, Vector3(1.5, 1.8, -3.02), Vector3(2.0, 0.05, 0.08), frame_m)
	var glass_m := mat(Color(0.75, 0.88, 0.95, 0.13), 0.1, 0.2)
	glass_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	box(self, Vector3(1.5, 1.8, -3.04), Vector3(2.0, 1.5, 0.02), glass_m)
	box(self, Vector3(0.32, 1.85, -2.82), Vector3(0.30, 1.9, 0.10), mat(Color(0.62, 0.38, 0.30), 1.0))
	box(self, Vector3(2.68, 1.85, -2.82), Vector3(0.30, 1.9, 0.10), mat(Color(0.62, 0.38, 0.30), 1.0))
	# left wall, right wall with DOOR opening z[0.7,1.9] y[0,2.15]
	box(self, Vector3(-3.3, 1.55, 0), Vector3(0.18, 3.1, 6.6), wall2_m)
	box(self, Vector3(3.3, 1.55, -1.15), Vector3(0.18, 3.1, 3.7), wall2_m)
	box(self, Vector3(3.3, 1.55, 2.6), Vector3(0.18, 3.1, 1.4), wall2_m)
	box(self, Vector3(3.3, 2.62, 1.3), Vector3(0.18, 0.95, 1.2), wall2_m)
	box(self, Vector3(3.3, 1.07, 0.68), Vector3(0.24, 2.15, 0.08), frame_m)
	box(self, Vector3(3.3, 1.07, 1.92), Vector3(0.24, 2.15, 0.08), frame_m)
	box(self, Vector3(3.3, 2.17, 1.3), Vector3(0.24, 0.08, 1.32), frame_m)
	# open door panel against wall (camera passes through opening, clearance)
	var door := Node3D.new()
	door.position = Vector3(3.38, 0, 1.92)
	door.rotation.y = -1.95
	add_child(door)
	box(door, Vector3(0, 1.05, -0.58), Vector3(0.06, 2.1, 1.16), mat(Color(0.45, 0.32, 0.22), 0.7))
	sph(door, Vector3(-0.08, 1.05, -1.05), 0.045, steel)
	# ceiling + beams + pendants
	box(self, Vector3(0, 3.18, 0), Vector3(6.8, 0.14, 6.8), mat(Color(0.94, 0.91, 0.85), 0.95))
	for bx in [-2.0, 0.0, 2.0]:
		box(self, Vector3(bx, 3.02, 0), Vector3(0.18, 0.18, 6.6), counter_m)
	for px in [-1.2, 1.2]:
		cyl(self, Vector3(px, 2.75, 0.6), 0.015, 0.55, dark)
		var shade := cyl(self, Vector3(px, 2.42, 0.6), 0.24, 0.22, mat(Color(0.16, 0.16, 0.18), 0.5, 0.4))
		shade.scale = Vector3(1, 1, 1)
		sph(self, Vector3(px, 2.32, 0.6), 0.07, mat(Color(1.0, 0.82, 0.55), 0.4, 0, 2.2))
		omni(self, Vector3(px, 2.25, 0.6), Color(1.0, 0.85, 0.65), 1.25, 7.0)
	# counter run along back wall + cabinets + handles
	box(self, Vector3(0.1, 0.45, -2.62), Vector3(5.6, 0.9, 0.66), cab_m)
	box(self, Vector3(0.1, 0.93, -2.60), Vector3(5.75, 0.07, 0.74), counter_m)
	for i in range(7):
		var cx := -2.35 + i * 0.8
		box(self, Vector3(cx, 0.48, -2.27), Vector3(0.68, 0.72, 0.04), cab2_m)
		cyl(self, Vector3(cx, 0.78, -2.22), 0.016, 0.30, steel, Vector3(0, 0, PI / 2))
	# upper cabinets left + open shelves right of window
	box(self, Vector3(-1.9, 2.25, -2.72), Vector3(2.2, 1.05, 0.42), cab_m)
	for i in range(3):
		box(self, Vector3(-2.62 + i * 0.72, 2.25, -2.49), Vector3(0.62, 0.92, 0.04), cab2_m)
	for sy in [1.55, 1.95]:
		box(self, Vector3(2.85, sy, -2.75), Vector3(0.75, 0.05, 0.38), counter_m)
		for j in range(3):
			cyl(self, Vector3(2.62 + j * 0.24, sy + 0.14, -2.75), 0.07, 0.22,
				mat([Color(0.85, 0.55, 0.30), Color(0.45, 0.62, 0.55), Color(0.80, 0.72, 0.45)][j], 0.4))
	# backsplash tiles strip
	box(self, Vector3(-1.4, 1.25, -2.90), Vector3(3.7, 0.55, 0.04), mat(Color(0.62, 0.76, 0.72), 0.35))
	# fridge (left) with animated door
	box(self, Vector3(-2.72, 0.95, -2.45), Vector3(0.95, 1.9, 0.78), mat(Color(0.82, 0.85, 0.87), 0.35, 0.5))
	box(self, Vector3(-2.72, 1.30, -2.10), Vector3(0.80, 1.15, 0.05), mat(Color(0.90, 0.95, 0.97), 0.5))
	for i in range(3):
		box(self, Vector3(-2.72, 0.95 + i * 0.38, -2.06), Vector3(0.74, 0.03, 0.10), white)
	for i in range(4):
		cyl(self, Vector3(-2.95 + i * 0.16, 1.72, -2.06), 0.045, 0.16,
			mat([Color(0.85, 0.35, 0.30), Color(0.95, 0.75, 0.35), Color(0.40, 0.70, 0.40), Color(0.90, 0.90, 0.92)][i], 0.5))
	fridge_door = Node3D.new()
	fridge_door.position = Vector3(-3.18, 0, -2.04)
	add_child(fridge_door)
	box(fridge_door, Vector3(0.46, 0.98, 0), Vector3(0.92, 1.86, 0.07), mat(Color(0.86, 0.89, 0.91), 0.3, 0.55))
	cyl(fridge_door, Vector3(0.82, 1.15, 0.09), 0.02, 0.55, steel)
	for i in range(3):
		box(fridge_door, Vector3(0.30 + i * 0.2, 1.55, 0.05), Vector3(0.13, 0.16, 0.02),
			mat([Color(0.95, 0.80, 0.40), Color(0.60, 0.80, 0.90), Color(0.95, 0.65, 0.60)][i], 0.9))
	# stove + sink on counter
	box(self, Vector3(-1.15, 0.98, -2.60), Vector3(0.85, 0.04, 0.58), dark)
	for dx in [-0.2, 0.2]:
		for dz in [-0.14, 0.14]:
			cyl(self, Vector3(-1.15 + dx, 1.01, -2.60 + dz), 0.11, 0.02, mat(Color(0.25, 0.25, 0.28), 0.5, 0.5))
	box(self, Vector3(0.15, 0.95, -2.60), Vector3(0.85, 0.06, 0.52), steel)
	cyl(self, Vector3(0.15, 1.18, -2.82), 0.03, 0.42, steel)
	cyl(self, Vector3(0.15, 1.38, -2.68), 0.025, 0.30, steel, Vector3(PI / 2, 0, 0))
	# microwave on counter right, door animated, glow inside
	var mw := Node3D.new()
	mw.position = Vector3(1.55, 0.97, -2.58)
	add_child(mw)
	box(mw, Vector3(0, 0.30, 0), Vector3(1.05, 0.60, 0.62), mat(Color(0.18, 0.18, 0.20), 0.45, 0.4))
	box(mw, Vector3(-0.08, 0.30, 0.20), Vector3(0.72, 0.46, 0.30), mat(Color(0.30, 0.26, 0.22), 0.8))
	cyl(mw, Vector3(-0.08, 0.10, 0.20), 0.24, 0.03, mat(Color(0.85, 0.85, 0.82), 0.4))
	mw_food = Node3D.new()
	mw_food.position = Vector3(-0.08, 0.12, 0.20)
	mw.add_child(mw_food)
	cyl(mw_food, Vector3(0, 0.05, 0), 0.17, 0.09, mat(Color(0.92, 0.92, 0.90), 0.4))
	sph(mw_food, Vector3(0, 0.11, 0), 0.15, mat(Color(0.88, 0.62, 0.35), 0.7), Vector3(1, 0.55, 1))
	mw_door = Node3D.new()
	mw_door.position = Vector3(-0.52, 0.30, 0.33)
	mw.add_child(mw_door)
	var door_glass := mat(Color(0.10, 0.12, 0.14, 0.55), 0.2, 0.3)
	door_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	box(mw_door, Vector3(0.36, 0, 0), Vector3(0.72, 0.52, 0.04), door_glass)
	box(mw_door, Vector3(0.36, 0.27, 0), Vector3(0.74, 0.05, 0.05), dark)
	box(mw_door, Vector3(0.36, -0.27, 0), Vector3(0.74, 0.05, 0.05), dark)
	cyl(mw_door, Vector3(0.68, 0, 0.07), 0.022, 0.42, steel)
	box(mw, Vector3(0.42, 0.30, 0.32), Vector3(0.18, 0.52, 0.03), mat(Color(0.24, 0.24, 0.27), 0.5))
	cyl(mw, Vector3(0.42, 0.42, 0.35), 0.055, 0.04, steel, Vector3(PI / 2, 0, 0))
	var btn := cyl(mw, Vector3(0.42, 0.20, 0.35), 0.045, 0.04, mat(Color(0.85, 0.30, 0.22), 0.4, 0, 0.4), Vector3(PI / 2, 0, 0))
	btn.name = "mw_button"
	mw_glow = omni(mw, Vector3(-0.08, 0.32, 0.25), Color(1.0, 0.75, 0.45), 0.0, 1.6)
	# counter props: CC0 models + jars/toaster/mugs (rich, >=10 props)
	model(self, "res://assets/models/vintage_electric_kettle/vintage_electric_kettle_1k.gltf", Vector3(-1.15, 1.02, -2.62), 1.0, 0.6)
	model(self, "res://assets/models/brass_pot_01/brass_pot_01_1k.gltf", Vector3(-0.55, 0.97, -2.70), 1.0)
	model(self, "res://assets/models/wooden_bowl_02/wooden_bowl_02_1k.gltf", Vector3(2.55, 0.97, -2.55), 1.0)
	model(self, "res://assets/models/food_apple_01/food_apple_01_1k.gltf", Vector3(2.48, 1.06, -2.55), 1.0)
	model(self, "res://assets/models/lemon/lemon_1k.gltf", Vector3(2.63, 1.05, -2.50), 1.0)
	model(self, "res://assets/models/wooden_cutting_board/wooden_cutting_board_1k.gltf", Vector3(0.85, 0.98, -2.45), 1.0, 0.4)
	model(self, "res://assets/models/potted_plant_04/potted_plant_04_1k.gltf", Vector3(0.75, 1.07, -2.95), 0.8)
	box(self, Vector3(-1.95, 1.10, -2.70), Vector3(0.42, 0.26, 0.28), steel)
	box(self, Vector3(-1.95, 1.24, -2.70), Vector3(0.30, 0.03, 0.06), dark)
	for i in range(3):
		cyl(self, Vector3(-0.15 + i * 0.22, 1.06, -2.88), 0.055, 0.18,
			mat([Color(0.90, 0.85, 0.70), Color(0.70, 0.45, 0.30), Color(0.55, 0.65, 0.50)][i], 0.35))
	# dining table foreground + chairs + tabletop props
	box(self, Vector3(-1.55, 0.74, 1.55), Vector3(1.9, 0.07, 1.05), counter_m)
	for dx in [-0.82, 0.82]:
		for dz in [-0.42, 0.42]:
			box(self, Vector3(-1.55 + dx, 0.36, 1.55 + dz), Vector3(0.08, 0.72, 0.08), counter_m)
	model(self, "res://assets/models/dining_chair_02/dining_chair_02_1k.gltf", Vector3(-2.15, 0, 2.25), 1.0, PI)
	model(self, "res://assets/models/dining_chair_02/dining_chair_02_1k.gltf", Vector3(-0.95, 0, 0.85), 1.0, 0.2)
	cyl(self, Vector3(-1.85, 0.83, 1.45), 0.06, 0.11, mat(Color(0.80, 0.35, 0.30), 0.4))
	cyl(self, Vector3(-1.25, 0.80, 1.70), 0.16, 0.03, white)
	model(self, "res://assets/models/food_apple_01/food_apple_01_1k.gltf", Vector3(-1.25, 0.84, 1.70), 0.9)
	# wall decor: clock, picture, hanging pans
	cyl(self, Vector3(-3.18, 2.25, -0.6), 0.30, 0.05, white, Vector3(0, 0, PI / 2))
	box(self, Vector3(-3.14, 2.32, -0.6), Vector3(0.03, 0.20, 0.03), dark, Vector3(0.5, 0, 0))
	box(self, Vector3(-3.18, 1.85, 0.9), Vector3(0.05, 0.85, 1.15), counter_m)
	box(self, Vector3(-3.14, 1.85, 0.9), Vector3(0.03, 0.72, 1.0), mat(Color(0.55, 0.70, 0.78), 0.9))
	sph(self, Vector3(-3.12, 2.02, 0.65), 0.13, mat(Color(0.95, 0.80, 0.45), 0.9), Vector3(0.25, 1, 1))
	for i in range(3):
		cyl(self, Vector3(-2.55 + i * 0.42, 1.52, -2.86), 0.15, 0.04, dark, Vector3(PI / 2, 0, 0))
	# ---------- exterior: ground, street, grounded 30-floor building ----------
	var ground_m := pbr("aerial_sand", Color(0.55, 0.62, 0.48), 1.0, 14.0)
	box(self, Vector3(4, -0.08, -18), Vector3(70, 0.12, 46), ground_m)
	box(self, Vector3(4, -0.01, -4.6), Vector3(30, 0.06, 3.0), pbr("sandstone_blocks_08", Color(0.78, 0.74, 0.68), 0.95, 8.0)) # sidewalk by house
	box(self, Vector3(4, 0.0, -9.5), Vector3(44, 0.05, 5.6), mat(Color(0.22, 0.22, 0.24), 0.95)) # street
	for i in range(11):
		box(self, Vector3(-14 + i * 3.6, 0.035, -9.5), Vector3(1.6, 0.02, 0.16), mat(Color(0.92, 0.88, 0.70), 0.9))
	box(self, Vector3(4, 0.0, -13.6), Vector3(44, 0.07, 2.4), pbr("sandstone_blocks_08", Color(0.80, 0.76, 0.70), 0.95, 8.0)) # far sidewalk
	# house exterior wall hint around window/door side
	# exterior skin WITH matching window + door holes (camera never through wall)
	var skin_m := pbr("yellow_plaster", Color(0.90, 0.82, 0.70), 0.95, 3.0)
	box(self, Vector3(-1.4, 1.55, -3.22), Vector3(3.8, 3.2, 0.1), skin_m)
	box(self, Vector3(2.9, 1.55, -3.22), Vector3(0.8, 3.2, 0.1), skin_m)
	box(self, Vector3(1.5, 0.52, -3.22), Vector3(2.0, 1.05, 0.1), skin_m)
	box(self, Vector3(1.5, 2.82, -3.22), Vector3(2.0, 0.56, 0.1), skin_m)
	box(self, Vector3(3.48, 1.55, -1.15), Vector3(0.1, 3.2, 3.7), skin_m)
	box(self, Vector3(3.48, 1.55, 2.6), Vector3(0.1, 3.2, 1.4), skin_m)
	box(self, Vector3(3.48, 2.62, 1.3), Vector3(0.1, 0.95, 1.2), skin_m)
	omni(self, Vector3(1.5, 2.0, -2.2), Color(0.85, 0.92, 1.0), 0.9, 5.0) # window daylight fill
	# building: 30 floors, base ON far sidewalk/land, contact plinth + entrance
	var bld := Node3D.new()
	bld.position = Vector3(5.0, 0, -21.0)
	add_child(bld)
	var bld_m := pbr("sandstone_blocks_08", Color(0.72, 0.62, 0.50), 0.95, 6.0)
	box(bld, Vector3(0, 0.35, 0), Vector3(13.4, 0.7, 6.4), mat(Color(0.45, 0.42, 0.40), 0.95)) # plinth grounded
	box(bld, Vector3(0, 14.2, 0), Vector3(12.0, 27.4, 5.6), bld_m)
	box(bld, Vector3(0, 28.15, 0), Vector3(12.6, 0.5, 6.2), mat(Color(0.40, 0.34, 0.30), 0.9))
	box(bld, Vector3(0, 1.25, 2.95), Vector3(2.4, 2.5, 0.35), mat(Color(0.25, 0.28, 0.32), 0.6)) # entrance
	box(bld, Vector3(0, 2.75, 3.25), Vector3(3.2, 0.18, 1.1), mat(Color(0.55, 0.32, 0.26), 0.8))
	for px2 in range(8):
		box(bld, Vector3(-5.6 + px2 * 1.6, 14.2, 2.86), Vector3(0.28, 27.4, 0.14), mat(Color(0.58, 0.48, 0.38), 0.95))
	for f in range(30):
		var fy := 1.55 + f * 0.9
		box(bld, Vector3(0, fy - 0.42, 2.86), Vector3(12.05, 0.09, 0.10), mat(Color(0.55, 0.46, 0.36), 0.9))
		for w in range(7):
			var wx := -4.8 + w * 1.6
			if f == 19 and w >= 3 and w <= 4:
				continue # resident open apartment
			var warm := f < 5
			var lit := (f * 7 + w * 3) % 4 != 0
			box(bld, Vector3(wx, fy, 2.84), Vector3(1.08, 0.74, 0.08), mat(Color(0.30, 0.28, 0.26), 0.7))
			var gc := Color(1.0, 0.70, 0.36) if warm else (Color(0.42, 0.60, 0.82) if lit else Color(0.22, 0.32, 0.46))
			var wm := mat(gc, 0.22, 0.35, 1.15 if warm else (0.38 if lit else 0.05))
			var win := box(bld, Vector3(wx, fy, 2.90), Vector3(0.92, 0.60, 0.05), wm)
			box(bld, Vector3(wx, fy, 2.94), Vector3(0.05, 0.60, 0.03), mat(Color(0.30, 0.28, 0.26), 0.7))
			if f % 3 == 0:
				box(bld, Vector3(wx, fy - 0.48, 3.12), Vector3(1.25, 0.07, 0.55), mat(Color(0.50, 0.42, 0.34), 0.9))
				box(bld, Vector3(wx, fy - 0.22, 3.38), Vector3(1.25, 0.05, 0.05), mat(Color(0.35, 0.33, 0.32), 0.6, 0.4))
			if (f + w) % 5 == 0:
				box(bld, Vector3(wx + 0.62, fy - 0.30, 2.95), Vector3(0.34, 0.28, 0.22), mat(Color(0.80, 0.82, 0.84), 0.6, 0.3))
			if warm:
				lower_windows.append(win)
			else:
				upper_windows.append(win)
	# resident apartment at floor 20: open box, sofa, lamp, rug
	var apt := Node3D.new()
	apt.position = Vector3(5.0 + 1.6, 1.55 + 19 * 0.9 - 0.45, -21.0 + 2.8)
	add_child(apt)
	box(apt, Vector3(0, -0.05, 0.7), Vector3(3.4, 0.12, 2.2), counter_m)
	box(apt, Vector3(0, 0.85, -0.35), Vector3(3.4, 1.9, 0.12), mat(Color(0.88, 0.80, 0.70), 0.95))
	box(apt, Vector3(-1.7, 0.85, 0.7), Vector3(0.12, 1.9, 2.2), mat(Color(0.85, 0.78, 0.68), 0.95))
	box(apt, Vector3(1.7, 0.85, 0.7), Vector3(0.12, 1.9, 2.2), mat(Color(0.85, 0.78, 0.68), 0.95))
	box(apt, Vector3(0, 0.42, 1.78), Vector3(3.4, 0.06, 0.06), mat(Color(0.35, 0.33, 0.32), 0.6, 0.4))
	for rx in range(7):
		cyl(apt, Vector3(-1.5 + rx * 0.5, 0.22, 1.78), 0.025, 0.44, mat(Color(0.35, 0.33, 0.32), 0.6, 0.4))
	# sofa
	box(apt, Vector3(-0.3, 0.32, 0.55), Vector3(1.9, 0.42, 0.85), mat(Color(0.28, 0.55, 0.55), 1.0))
	box(apt, Vector3(-0.3, 0.72, 0.18), Vector3(1.9, 0.65, 0.28), mat(Color(0.24, 0.48, 0.48), 1.0))
	box(apt, Vector3(-1.32, 0.58, 0.55), Vector3(0.28, 0.55, 0.85), mat(Color(0.24, 0.48, 0.48), 1.0))
	box(apt, Vector3(0.72, 0.58, 0.55), Vector3(0.28, 0.55, 0.85), mat(Color(0.24, 0.48, 0.48), 1.0))
	box(apt, Vector3(0.95, 0.55, 0.55), Vector3(0.55, 0.14, 0.70), mat(Color(0.80, 0.45, 0.35), 1.0)) # blanket
	cyl(apt, Vector3(1.35, 0.65, 0.15), 0.035, 1.3, dark)
	sph(apt, Vector3(1.35, 1.38, 0.15), 0.16, mat(Color(0.75, 0.85, 1.0), 0.4, 0, 1.2))
	omni(apt, Vector3(0.6, 1.3, 0.9), Color(0.75, 0.85, 1.0), 0.9, 4.0)
	# neighbouring buildings + trees + lamps + parked car shapes
	for cfg in [[-9.0, -23.0, 15.0], [18.0, -24.0, 19.0], [-16.0, -18.0, 11.0]]:
		box(self, Vector3(cfg[0], cfg[2] * 0.5, cfg[1]), Vector3(8, cfg[2], 6), pbr("yellow_plaster", Color(0.78, 0.72, 0.66), 0.95, 5.0))
		for f in range(int(cfg[2] / 1.4)):
			for w in range(4):
				box(self, Vector3(cfg[0] - 2.7 + w * 1.8, 1.4 + f * 1.4, cfg[1] + 3.03), Vector3(0.9, 0.8, 0.06),
					mat(Color(0.55, 0.68, 0.82), 0.4, 0.1, 0.35))
	for tx in [-6.0, -1.0, 11.5, 15.0]:
		cyl(self, Vector3(tx, 0.9, -13.4), 0.11, 1.8, mat(Color(0.38, 0.28, 0.20), 1.0))
		sph(self, Vector3(tx, 2.5, -13.4), 1.05, mat(Color(0.30, 0.52, 0.30), 1.0), Vector3(1, 1.15, 1))
		sph(self, Vector3(tx + 0.6, 2.0, -13.2), 0.7, mat(Color(0.36, 0.58, 0.32), 1.0))
	for lx in [-4.0, 8.0, 14.0]:
		model(self, "res://assets/models/street_lamp_01/street_lamp_01_1k.gltf", Vector3(lx, 0, -12.6), 1.0)
	for sx in [-3.0, 0.5, 12.0]:
		model(self, "res://assets/models/shrub_02/shrub_02_1k.gltf", Vector3(sx, 0, -14.6), 1.2)
	# simple parked car (grounded, wheels on street)
	var car := Node3D.new()
	car.position = Vector3(-3.5, 0, -11.6)
	add_child(car)
	box(car, Vector3(0, 0.55, 0), Vector3(3.6, 0.62, 1.6), mat(Color(0.65, 0.25, 0.22), 0.35, 0.5))
	box(car, Vector3(-0.15, 1.08, 0), Vector3(1.9, 0.55, 1.45), mat(Color(0.20, 0.30, 0.40), 0.25, 0.4))
	for dx in [-1.25, 1.25]:
		for dz in [-0.82, 0.82]:
			cyl(car, Vector3(dx, 0.34, dz), 0.34, 0.16, dark, Vector3(PI / 2, 0, 0))

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--from-frame="):
			from_frame = a.trim_prefix("--from-frame=").to_int()
		elif a.begins_with("--to-frame="):
			to_frame = a.trim_prefix("--to-frame=").to_int()
	frame = from_frame
	# environment / sky / softer ACES
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var pano := PanoramaSkyMaterial.new()
	if ResourceLoader.exists("res://assets/qwantani_morning_puresky_1k.hdr"):
		pano.panorama = load("res://assets/qwantani_morning_puresky_1k.hdr")
	sky.sky_material = pano
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.78
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.02
	env.tonemap_white = 4.5
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.04
	env.adjustment_saturation = 1.08
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.84, 0.90)
	env.fog_density = 0.004
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-42), deg_to_rad(28), 0)
	sun.light_color = Color(1.0, 0.90, 0.78)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)
	build_environment()
	hero = build_character(Color(0.88, 0.48, 0.18), Color(0.22, 0.36, 0.60), Color(0.32, 0.20, 0.13), true)
	add_child(hero.root)
	resident = build_character(Color(0.90, 0.68, 0.25), Color(0.55, 0.30, 0.45), Color(0.15, 0.12, 0.10), false)
	resident.root.scale = Vector3.ONE * 0.82
	add_child(resident.root)
	# carried bowl (hero hands)
	bowl = Node3D.new()
	add_child(bowl)
	cyl(bowl, Vector3(0, 0, 0), 0.19, 0.10, mat(Color(0.92, 0.92, 0.90), 0.4))
	sph(bowl, Vector3(0, 0.06, 0), 0.16, mat(Color(0.88, 0.62, 0.35), 0.7), Vector3(1, 0.55, 1))
	# steam puffs
	var steam_m := mat(Color(1, 1, 1, 0.16), 1.0)
	steam_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in range(14):
		var s := sph(self, Vector3.ZERO, 0.09, steam_m)
		s.visible = false
		steam.append(s)
	# wave arcs
	var wave_m := mat(Color(1.0, 0.60, 0.22, 0.55), 0.4, 0, 1.1)
	wave_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in range(5):
		var w := torus(self, Vector3.ZERO, 0.90, 1.0, wave_m, Vector3(PI / 2, 0, 0))
		w.visible = false
		waves.append(w)
	cam = Camera3D.new()
	cam.fov = 55.0
	cam.near = 0.05
	cam.far = 160.0
	add_child(cam)
	apply_time(float(frame) / FPS)

func ss(a: float, b: float, t: float) -> float:
	return smoothstep(a, b, clampf(t, a, b))

func seg(t: float, a: float, b: float, va: Vector3, vb: Vector3) -> Vector3:
	return va.lerp(vb, ss(a, b, t))

func walk_pose(c: Dictionary, dist: float, carry: bool, t: float) -> void:
	# planted feet: phase from distance/stride; root speed = stride/cycle = 1.575
	var ph := dist / 0.945 * TAU
	var s := sin(ph)
	var bob := absf(cos(ph)) * 0.045
	c.root.position.y = bob
	pose(c,
		Vector3(-0.95, 0, 0.55) if carry else Vector3(s * 0.65, 0, 0.18), -0.55 if carry else -0.25,
		Vector3(-0.95, 0, -0.55) if carry else Vector3(-s * 0.65, 0, -0.18), -0.55 if carry else -0.25,
		s * 0.62, maxf(0.0, -cos(ph)) * 0.85, -s * 0.62, maxf(0.0, cos(ph)) * 0.85,
		0.06, sin(t * 2.0) * 0.03)

func apply_time(t: float) -> void:
	# ---------- hero timeline (voice 44.2s, button ~4.0s) ----------
	var hp := Vector3(-2.05, 0, -1.35) # at fridge
	var face_y := -0.5
	var fridge_open := 0.0
	var mw_open := 0.0
	var glow := 0.0
	var bowl_mode := 0 # 0 hidden/fridge, 1 carried, 2 in microwave, 3 carried hot
	var mouth := 0.0
	var brow := 0.0
	if t < 1.3:
		fridge_open = ss(0.15, 0.7, t)
		face_y = lerpf(-0.4, -1.85, ss(0.0, 0.5, t)) # turn to fridge (left/back)
		pose(hero, Vector3(-1.25, 0, 0.25), -0.35, Vector3(-0.35, 0, -0.2), -0.5,
			0.08, 0.05, -0.08, 0.05, 0.10, 0.05)
		if t > 0.75:
			bowl_mode = 1
	elif t < 2.9:
		fridge_open = 1.0 - ss(1.3, 1.7, t)
		var k := ss(1.3, 2.9, t)
		hp = Vector3(-2.05, 0, -1.35).lerp(Vector3(1.15, 0, -1.55), k)
		hp.z += sin(k * PI) * 0.55 # arc around table/counter clearance
		face_y = lerpf(-1.35, 0.15, k) # walk right then face microwave
		bowl_mode = 1
		walk_pose(hero, k * 3.55, true, t)
	elif t < 4.3:
		hp = Vector3(1.25, 0, -1.62)
		face_y = 2.35 # three-quarter to microwave, face readable
		mw_open = ss(2.9, 3.3, t) * (1.0 - ss(3.65, 3.95, t))
		bowl_mode = 1 if t < 3.45 else 2
		var press := ss(3.9, 4.05, t) * (1.0 - ss(4.15, 4.35, t))
		pose(hero, Vector3(-0.55, 0, 0.35), -0.7, Vector3(-1.15 - press * 0.25, 0, -0.15), -0.25 + press * 0.2,
			0.06, 0.04, -0.06, 0.04, 0.12, 0.0)
	elif t < 10.8:
		# waiting: acting in motion, pace small planted steps, peek, tap shoe
		bowl_mode = 2
		glow = 1.0
		var pace := sin((t - 4.3) * 0.85)
		hp = Vector3(1.05 + pace * 0.42, 0, -1.35 + absf(pace) * 0.12)
		face_y = 2.15 + pace * 0.55
		var step := sin((t - 4.3) * 3.4)
		var peek := ss(7.6, 8.1, t) * (1.0 - ss(9.0, 9.5, t))
		pose(hero,
			Vector3(step * 0.35 - peek * 0.5, 0, 0.45), -0.9,
			Vector3(-step * 0.35 - peek * 0.5, 0, -0.45), -0.9,
			step * 0.30, maxf(0.0, -cos((t - 4.3) * 3.4)) * 0.5,
			-step * 0.30, maxf(0.0, cos((t - 4.3) * 3.4)) * 0.5,
			0.05 + peek * 0.22, sin(t * 1.7) * 0.06)
		hero.root.position.y = absf(cos((t - 4.3) * 3.4)) * 0.025
		brow = 0.18
	elif t < 14.5:
		hp = Vector3(1.22, 0, -1.58)
		mw_open = ss(10.8, 11.25, t)
		glow = 1.0 - ss(10.8, 11.2, t)
		bowl_mode = 2 if t < 11.6 else 3
		var shock := ss(12.6, 12.95, t) * (1.0 - ss(13.9, 14.5, t))
		face_y = lerpf(2.35, 0.35, ss(11.8, 12.6, t)) # turn to camera for bite/shock
		pose(hero,
			Vector3(-0.8 - shock * 1.9, 0, 0.5 + shock * 0.5), -0.5 + shock * 0.3,
			Vector3(-1.5 - shock * 1.2, 0, -0.5 - shock * 0.5), -1.15 + shock * 0.8,
			0.10, 0.08, -0.10, 0.08, 0.08 - shock * 0.12, shock * 0.10)
		mouth = shock
		brow = shock * 0.55
		hero.root.position.y = shock * 0.10 * sin(minf((t - 12.6) * 9.0, PI))
	elif t < 17.5:
		hp = Vector3(1.05, 0, -1.30)
		mw_open = 1.0 - ss(14.5, 15.0, t)
		bowl_mode = 3
		face_y = lerpf(0.3, 2.2, ss(15.2, 16.4, t)) # look toward window/building
		pose(hero, Vector3(-0.85, 0, 0.55), -0.55, Vector3(-2.15, 0, -0.35), -0.12,
			0.07, 0.05, -0.07, 0.05, 0.04, 0.10)
		brow = 0.35
	elif t < 38.5:
		# analogy outside: hero waits by window inside, small acting
		hp = Vector3(1.35, 0, -1.85)
		face_y = 2.45
		bowl_mode = 3
		var sway := sin(t * 1.4)
		pose(hero, Vector3(-0.85, 0, 0.55), -0.55, Vector3(-0.35 + sway * 0.12, 0, -0.3), -0.8,
			0.06, 0.05, -0.06, 0.05, 0.05, sway * 0.05)
	else:
		# loop return: walk back to fridge, press again echo
		var k := ss(39.2, 42.2, t)
		hp = Vector3(1.15, 0, -1.45).lerp(Vector3(-2.05, 0, -1.35), k)
		hp.z += sin(k * PI) * 0.55
		face_y = lerpf(-1.8, -2.6, k)
		fridge_open = ss(42.2, 42.8, t)
		bowl_mode = 3 if t < 39.2 else (1 if t > 42.7 else 0)
		if t >= 39.2 and t < 42.2:
			walk_pose(hero, k * 3.55, false, t)
		else:
			pose(hero, Vector3(-1.2, 0, 0.3), -0.4, Vector3(-0.4, 0, -0.2), -0.5,
				0.08, 0.05, -0.08, 0.05, 0.10, 0.04)
	if t >= 2.9 and not (t >= 1.3 and t < 2.9) and not (t >= 39.2 and t < 42.2):
		if t < 4.3 or t >= 10.8:
			pass
	hero.root.position.x = hp.x
	hero.root.position.z = hp.z
	if not ((t >= 1.3 and t < 2.9) or (t >= 4.3 and t < 10.8) or (t >= 39.2 and t < 42.2) or (t >= 12.6 and t < 14.5)):
		hero.root.position.y = sin(t * 2.2) * 0.012
	hero.root.rotation.y = face_y
	var blink := 1.0 if fmod(t, 3.7) < 0.09 else 0.0
	face(hero, mouth, brow, blink)
	fridge_door.rotation.y = -fridge_open * 1.85
	mw_door.rotation.y = -mw_open * 1.95
	mw_glow.light_energy = glow * (1.5 + sin(t * 22.0) * 0.18)
	mw_food.rotation.y = t * (2.2 if glow > 0.05 else 0.0)
	mw_food.visible = bowl_mode == 2
	# bowl in hands: in front of torso
	bowl.visible = bowl_mode == 1 or bowl_mode == 3
	if bowl.visible:
		var fwd := Vector3(sin(face_y), 0, cos(face_y))
		bowl.position = hero.root.position + fwd * 0.48 + Vector3(0, 1.08 + hero.root.position.y, 0)
	# steam from bowl/microwave when hot
	var steam_on := (t > 6.8 and t < 10.8) or (t > 11.2 and t < 16.5)
	for i in range(steam.size()):
		var s: MeshInstance3D = steam[i]
		s.visible = steam_on
		if steam_on:
			var ph := fmod(t * 0.55 + i * 0.173, 1.0)
			var base := Vector3(1.47, 1.45, -2.30) if t < 11.2 else bowl.position + Vector3(0, 0.12, 0)
			s.position = base + Vector3(sin(i * 2.7 + t * 2.0) * 0.09, ph * 0.75, cos(i * 1.9) * 0.06)
			var sc := 0.35 + ph * 0.85
			s.scale = Vector3.ONE * sc
	# resident: seated on sofa floor 20, shivering, blanket
	var apt_base := Vector3(6.6, 1.55 + 19 * 0.9 - 0.45, -21.0 + 2.8)
	var shiver := sin(t * 26.0) * 0.018
	resident.root.position = apt_base + Vector3(-0.55 + shiver, 0.28, 1.05)
	resident.root.rotation.y = 0.15
	pose(resident,
		Vector3(-0.55, 0, 0.75), -1.15, Vector3(-0.55, 0, -0.75), -1.15,
		-1.35, 1.45, -1.35, 1.45, 0.16, shiver * 2.2)
	face(resident, 0.25, 0.5, blink)
	# waves: from street toward building lower floors, reflect
	var wave_on := t > 20.5 and t < 37.5
	for i in range(waves.size()):
		var w: MeshInstance3D = waves[i]
		w.visible = wave_on
		if wave_on:
			var ph := fmod((t - 20.5) * 0.16 + i * 0.2, 1.0)
			var inbound := ph < 0.62
			var k := ph / 0.62 if inbound else (ph - 0.62) / 0.38
			var z := lerpf(-8.5, -17.9, k) if inbound else lerpf(-17.9, -10.5, k)
			var y := lerpf(2.2, 3.4, k) if inbound else lerpf(3.4, 5.2, k)
			w.position = Vector3(5.0 + sin(i * 1.7) * 1.6, y, z)
			var sc := 0.45 + ph * 0.85
			w.scale = Vector3(sc, sc, 1)
			w.rotation = Vector3(PI / 2, 0, 0)
	# lower floors warm pulse, upper stay cold blue
	var pulse := 1.35 + sin(t * 3.2) * 0.45 if wave_on else 1.4
	for win in lower_windows:
		win.mesh.material.emission_energy_multiplier = pulse
	# ---------- camera: inside built space, through door opening only ----------
	# Keys: [time, pos, look]. Kitchen pos z>-1.9..2.9, x in [-2.7,2.7];
	# door passage x 2.7->4.3 at z=1.3 (opening z 0.7..1.9, clearance);
	# exterior x>=4.3 then street. Return same door. Never through wall.
	var keys := [
		[0.0, Vector3(2.15, 1.80, 2.85), Vector3(-1.9, 1.20, -2.0)],
		[1.6, Vector3(-0.7, 1.65, 0.9), Vector3(-2.45, 1.2, -2.1)],
		[2.9, Vector3(-0.35, 1.60, 1.45), Vector3(1.15, 1.20, -1.8)],
		[4.3, Vector3(2.55, 1.55, -0.25), Vector3(1.35, 1.25, -2.45)],
		[6.5, Vector3(0.15, 1.45, 0.55), Vector3(1.35, 1.25, -2.2)],
		[8.8, Vector3(2.60, 1.45, -0.55), Vector3(1.35, 1.30, -2.5)],
		[10.8, Vector3(0.55, 1.6, 0.35), Vector3(1.3, 1.3, -2.1)],
		[12.8, Vector3(0.15, 1.60, 0.85), Vector3(1.20, 1.35, -1.55)],
		[14.8, Vector3(-0.55, 1.7, 1.15), Vector3(1.2, 1.4, -1.7)],
		[16.8, Vector3(0.35, 1.75, 0.75), Vector3(1.7, 1.75, -2.95)],
		[18.2, Vector3(2.45, 1.65, 1.3), Vector3(4.6, 1.6, 1.3)],
		[19.4, Vector3(4.45, 1.7, 1.3), Vector3(5.2, 3.2, -14.0)],
		[21.0, Vector3(5.2, 1.9, -4.6), Vector3(5.0, 6.5, -20.5)],
		[24.0, Vector3(1.8, 2.4, -9.8), Vector3(5.0, 7.5, -20.5)],
		[27.0, Vector3(5.0, 3.2, -11.5), Vector3(5.4, 13.0, -20.5)],
		[30.0, Vector3(6.6, 17.9, -12.8), Vector3(6.45, 18.15, -18.2)],
		[33.5, Vector3(9.2, 18.5, -14.2), Vector3(6.4, 18.1, -18.2)],
		[36.0, Vector3(4.6, 6.0, -11.8), Vector3(5.0, 9.0, -20.5)],
		[37.8, Vector3(4.7, 1.8, -3.6), Vector3(3.4, 1.6, 1.3)],
		[39.0, Vector3(4.45, 1.7, 1.3), Vector3(1.2, 1.35, -0.6)],
		[40.2, Vector3(2.35, 1.65, 1.3), Vector3(-0.6, 1.25, -0.9)],
		[42.2, Vector3(-0.5, 1.6, 1.0), Vector3(-2.4, 1.2, -2.1)],
		[44.0, Vector3(2.15, 1.80, 2.85), Vector3(-1.9, 1.20, -2.0)],
	]
	var pos: Vector3 = keys[-1][1]
	var look: Vector3 = keys[-1][2]
	for i in range(keys.size() - 1):
		if t >= keys[i][0] and t <= keys[i + 1][0]:
			var k := ss(keys[i][0], keys[i + 1][0], t)
			pos = (keys[i][1] as Vector3).lerp(keys[i + 1][1], k)
			look = (keys[i][2] as Vector3).lerp(keys[i + 1][2], k)
			break
	# gentle continuous drift, never still
	pos += Vector3(sin(t * 0.55) * 0.045, sin(t * 0.8) * 0.03, cos(t * 0.45) * 0.04)
	cam.position = pos
	cam.look_at(look, Vector3.UP)
	# head turns toward camera (face readable, acting) within neck limits
	for c in [hero, resident]:
		var to_cam: Vector3 = pos - c.root.position
		var want := atan2(to_cam.x, to_cam.z) - c.root.rotation.y
		while want > PI:
			want -= TAU
		while want < -PI:
			want += TAU
		c.head.rotation.y = clampf(want, -0.85, 0.85)

func _process(_delta: float) -> void:
	frame += 1
	if frame >= to_frame:
		get_tree().quit()
		return
	apply_time(float(frame) / FPS)
