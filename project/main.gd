extends Node3D
## Microwave V7 real CC0 props + tower depth + softer light — rich Godot kitchen environment (EM Clips). V4 copy + guard fixes:
## stick arms/legs character (no sleeves/cuffs), door swing clear of character,
## hero framing keeps legs, softer cabinets/face, hazy gradient sky + lit tower,
## muted realistic props (no orange cylinders/cartoon pots).
## softer exposure, distant 30-floor tower geometry through a real window opening,
## muted rug + layered soft contact shadows, bevels/handles/grout/wood-grain detail,
## multi-angle moving camera (wide/track/OTS/close/window/reverse/shocked/pull),
## press alignment to button row 2, watch acting (lean/foot-tap bob). No local render.
## Character (man.png Sprite3D) is UNCHANGED from microwave-hero.
## Named, animation-ready nodes: Fridge/FridgeDoorPivot, Microwave/MicrowaveDoorPivot,
## Microwave/Turntable, Building30Cutaway (transition zone, frame right).
## Still:  godot --path . --resolution 720x1280 -- --out=/tmp/shot.jpg [--cam=hero|microwave|building] [--door=0..1] [--fridge=0..1] [--turn=deg]
## Movie:  godot --path . --write-movie out.avi --fixed-fps 30 --resolution 720x1280 -- --movie
##         (final plate renders on GitHub; local render is check-only)

var frames := 0
var out_path := "/tmp/microwave-v4.png"
var movie_mode := false
var chunk_mode := false
var from_frame := 0
var to_frame := 0
var cam_mode := "hero"
var door_open := 0.0
var fridge_open := 0.92
var turn_deg := 0.0
var mw_door: Node3D
var fridge_door: Node3D
var turntable: Node3D
var steam_nodes: Array = []
var wave_nodes: Array = []
var resident: Node3D
var t := 0.0
var hero_time := -1.0
var char_root: Node3D
var char_sprite: Sprite3D
var char_tilt: Node3D
var char_shadow_root: Node3D
var mw_cavity_light: OmniLight3D
var mw_panel_light: OmniLight3D
var mw_dial: Node3D
var cam_node: Camera3D
var char_cache := {}

# ---------- materials ----------
func std(c: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c; m.roughness = rough; m.metallic = metal
	if c.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func pbr(id: String, uv := Vector2.ONE, tint := Color.WHITE, rough_mul := 1.0) -> StandardMaterial3D:
	var base := "res://assets/pbr/" + id
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(base + "_diff_2k.jpg")
	m.albedo_color = tint
	m.set("texture_repeat", 1)  # TEXTURE_REPEAT_ENABLED
	m.uv1_scale = Vector3(uv.x, uv.y, 1.0)
	m.normal_enabled = true
	m.normal_texture = load(base + "_nor_gl_2k.jpg")
	m.roughness = rough_mul
	m.roughness_texture = load(base + "_rough_2k.jpg")
	m.ao_enabled = true
	m.ao_texture = load(base + "_ao_2k.jpg")
	m.ao_light_affect = 0.55
	return m

func emis(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c; m.emission_enabled = true; m.emission = c
	m.emission_energy_multiplier = e; m.roughness = 0.45
	return m

# ---------- primitives (parent-aware) ----------
func B(p: Node3D, pos: Vector3, size: Vector3, m: Material, rot := Vector3.ZERO, nm := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new()
	b.size = size; b.material = m; mi.mesh = b
	mi.position = pos; mi.rotation_degrees = rot
	if nm != "": mi.name = nm
	p.add_child(mi); return mi

func C(p: Node3D, pos: Vector3, r: float, h: float, m: Material, rot := Vector3.ZERO, seg := 24, r_top := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var c := CylinderMesh.new()
	c.top_radius = r if r_top < 0.0 else r_top; c.bottom_radius = r
	c.height = h; c.radial_segments = seg; c.material = m; mi.mesh = c
	mi.position = pos; mi.rotation_degrees = rot
	p.add_child(mi); return mi

func S(p: Node3D, pos: Vector3, dia: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var s := SphereMesh.new()
	s.radius = 0.5; s.height = 1.0; s.radial_segments = 24; s.rings = 16; s.material = m
	mi.mesh = s; mi.position = pos; mi.scale = dia
	p.add_child(mi); return mi

func TOR(p: Node3D, pos: Vector3, inner: float, outer: float, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var tm := TorusMesh.new()
	tm.inner_radius = inner; tm.outer_radius = outer; tm.rings = 32; tm.ring_segments = 12
	tm.material = m; mi.mesh = tm; mi.position = pos; mi.rotation_degrees = rot
	p.add_child(mi); return mi

func omni(p: Node3D, pos: Vector3, c: Color, e: float, rng: float, shadow := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos; l.light_color = c; l.light_energy = e
	l.omni_range = rng; l.shadow_enabled = shadow
	l.omni_attenuation = 1.15
	p.add_child(l); return l

func node3d(p: Node3D, pos: Vector3, nm: String) -> Node3D:
	var n := Node3D.new(); n.position = pos; n.name = nm; p.add_child(n); return n

# layered elliptical contact shadow: soft falloff, no hard blob edge
func soft_shadow(p: Node3D, pos: Vector3, rx: float, rz: float, alpha := 0.3) -> Node3D:
	var root := node3d(p, pos, "SoftShadow")
	var layers := [[1.18, 0.32], [0.92, 0.42], [0.66, 0.55]]
	for i in range(layers.size()):
		var mi := MeshInstance3D.new(); var cm := CylinderMesh.new()
		cm.top_radius = 1.0; cm.bottom_radius = 1.0; cm.height = 0.005; cm.radial_segments = 36
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.05, 0.04, 0.04, alpha * layers[i][1])
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cm.material = m; mi.mesh = cm
		mi.scale = Vector3(rx * layers[i][0], 1.0, rz * layers[i][0])
		mi.position = Vector3(0, 0.004 + i * 0.003, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root

# shared palette (refs: cream cabinets + oak trim, stainless appliances, beige tower)
var M := {}
func build_materials() -> void:
	M["floor"] = pbr("weathered_brown_planks", Vector2(3.6, 3.6), Color(0.84, 0.75, 0.64))
	M["plaster"] = pbr("painted_plaster_wall", Vector2(2.4, 1.5), Color(0.78, 0.74, 0.66))
	M["plaster_side"] = pbr("painted_plaster_wall", Vector2(2.0, 1.5), Color(0.72, 0.68, 0.6))
	M["stone"] = pbr("painted_plaster_wall", Vector2(2.6, 0.9), Color(0.82, 0.8, 0.76), 0.4)
	M["oak"] = pbr("dark_paneled_wood", Vector2(1.2, 0.5), Color(1.05, 0.86, 0.64), 0.72)
	M["oak_light"] = pbr("dark_paneled_wood", Vector2(0.8, 0.35), Color(1.3, 1.05, 0.78), 0.8)
	M["oak_dark"] = pbr("dark_paneled_wood", Vector2(1.6, 0.4), Color(0.72, 0.56, 0.42), 0.85)
	M["tower"] = pbr("sandstone_blocks_08", Vector2(1.0, 4.0), Color(0.92, 0.84, 0.72))
	M["rug_field"] = pbr("denim_fabric", Vector2(2.4, 1.4), Color(1.12, 0.74, 0.58), 1.0)
	M["sage_fabric"] = pbr("denim_fabric", Vector2(1.2, 1.2), Color(0.52, 0.82, 0.68), 1.0)
	M["cream"] = std(Color(0.72, 0.68, 0.6), 0.52)
	M["cream_l"] = std(Color(0.76, 0.72, 0.64), 0.46)
	M["cream_d"] = std(Color(0.6, 0.56, 0.49), 0.58)
	M["sage"] = std(Color(0.27, 0.4, 0.36), 0.58)
	M["steel"] = std(Color(0.68, 0.71, 0.74), 0.34, 0.85)
	M["steel_d"] = std(Color(0.37, 0.4, 0.44), 0.42, 0.75)
	M["chrome"] = std(Color(0.82, 0.84, 0.86), 0.2, 0.95)
	M["black"] = std(Color(0.07, 0.07, 0.08), 0.42, 0.2)
	M["glass_dark"] = std(Color(0.05, 0.07, 0.09, 0.62), 0.12, 0.4)
	M["glass"] = std(Color(0.78, 0.88, 0.92, 0.3), 0.1, 0.1)
	M["brass"] = std(Color(0.76, 0.57, 0.26), 0.34, 0.9)
	M["white"] = std(Color(0.8, 0.8, 0.78), 0.42)
	M["terra"] = std(Color(0.48, 0.3, 0.22), 0.9)
	M["leaf"] = std(Color(0.2, 0.36, 0.22), 0.95)
	M["leaf_l"] = std(Color(0.3, 0.44, 0.27), 0.95)
	M["linen"] = std(Color(0.84, 0.77, 0.66), 0.95)
	M["curtain"] = std(Color(0.52, 0.56, 0.48), 0.98)  # muted sage linen, no orange cylinders

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out_path = a.trim_prefix("--out=")
		elif a == "--movie": movie_mode = true
		elif a.begins_with("--from-frame="): from_frame = a.trim_prefix("--from-frame=").to_int(); chunk_mode = true; movie_mode = true
		elif a.begins_with("--to-frame="): to_frame = a.trim_prefix("--to-frame=").to_int()
		elif a.begins_with("--cam="): cam_mode = a.trim_prefix("--cam=")
		elif a.begins_with("--door="): door_open = clampf(a.trim_prefix("--door=").to_float(), 0.0, 1.0)
		elif a.begins_with("--fridge="): fridge_open = clampf(a.trim_prefix("--fridge=").to_float(), 0.0, 1.0)
		elif a.begins_with("--turn="): turn_deg = a.trim_prefix("--turn=").to_float()
		elif a.begins_with("--time="): hero_time = a.trim_prefix("--time=").to_float()
	build_materials()
	lighting()
	room()
	fridge()
	counter_run()
	window_zone()
	microwave()
	props()
	real_props()
	building30()
	pendants()
	foreground()
	man()
	camera()
	apply_pose()

func apply_pose() -> void:
	if mw_door: mw_door.rotation_degrees.y = -82.0 * door_open  # v5: swing arc stays clear of character
	if fridge_door: fridge_door.rotation_degrees.y = -102.0 * fridge_open
	if turntable: turntable.rotation_degrees.y = turn_deg

# public animation hooks for the plate build
func set_microwave_door(open01: float) -> void:
	door_open = clampf(open01, 0.0, 1.0); apply_pose()
func set_fridge_door(open01: float) -> void:
	fridge_open = clampf(open01, 0.0, 1.0); apply_pose()
func set_turntable(deg: float) -> void:
	turn_deg = deg; apply_pose()

func lighting() -> void:
	var we := WorldEnvironment.new(); var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.17, 0.2, 0.25)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.96, 0.9, 0.82)
	env.ambient_light_energy = 0.27
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.79
	env.adjustment_enabled = true
	env.adjustment_brightness = 0.97
	env.adjustment_contrast = 1.0
	env.adjustment_saturation = 0.98
	env.glow_enabled = true; env.glow_intensity = 0.08; env.glow_strength = 0.45
	we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -28, 0)
	sun.light_color = Color(1.0, 0.94, 0.86); sun.light_energy = 0.17
	sun.shadow_enabled = true; sun.shadow_blur = 3.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	add_child(sun)
	var fill := omni(self, Vector3(0.0, 2.6, 0.6), Color(1.0, 0.9, 0.76), 0.4, 7.0, true)
	omni(self, Vector3(-0.02, 2.62, -1.7), Color(0.88, 0.94, 1.0), 0.3, 4.5)  # soft window key
	fill.shadow_blur = 1.4

func room() -> void:
	var r := node3d(self, Vector3.ZERO, "Room")
	B(r, Vector3(0, -0.05, 0.4), Vector3(9, 0.1, 8.4), M["floor"], Vector3.ZERO, "Floor")
	# back wall built around a REAL window opening x[-0.60,0.56] y[1.98,3.26]:
	# exterior tower/sky geometry sits behind it with true parallax (not a painted plane)
	B(r, Vector3(-2.55, 1.95, -2.72), Vector3(3.9, 3.9, 0.2), M["plaster"], Vector3.ZERO, "BackWallL")
	B(r, Vector3(2.53, 1.95, -2.72), Vector3(3.94, 3.9, 0.2), M["plaster"], Vector3.ZERO, "BackWallR")
	B(r, Vector3(-0.02, 0.99, -2.72), Vector3(1.16, 1.98, 0.2), M["plaster"], Vector3.ZERO, "BackWallBelowWindow")
	B(r, Vector3(-0.02, 3.58, -2.72), Vector3(1.16, 0.64, 0.2), M["plaster"], Vector3.ZERO, "BackWallAboveWindow")
	B(r, Vector3(-0.585, 2.62, -2.72), Vector3(0.03, 1.28, 0.2), M["cream_d"])  # jamb reveals
	B(r, Vector3(0.545, 2.62, -2.72), Vector3(0.03, 1.28, 0.2), M["cream_d"])
	B(r, Vector3(-0.02, 3.245, -2.72), Vector3(1.16, 0.03, 0.2), M["cream_d"])
	B(r, Vector3(-0.02, 1.995, -2.72), Vector3(1.16, 0.03, 0.2), M["cream_d"])
	B(r, Vector3(-3.1, 1.95, 0.4), Vector3(0.2, 3.9, 8.4), M["plaster_side"])
	B(r, Vector3(3.1, 1.95, 0.4), Vector3(0.2, 3.9, 8.4), M["plaster_side"])
	B(r, Vector3(0, 3.88, 0.4), Vector3(9, 0.16, 8.4), M["cream_d"])
	for z in [-2.0, -0.6, 0.9]:
		B(r, Vector3(0, 3.74, z), Vector3(6.4, 0.14, 0.2), M["oak_dark"])  # wood-grain beams
	B(r, Vector3(0, 3.66, -2.6), Vector3(6.4, 0.1, 0.06), M["cream"])
	B(r, Vector3(0, 0.07, -2.6), Vector3(6.4, 0.14, 0.04), M["cream_d"])
	# muted rug: woven denim-PBR field, desaturated border/stripes (no saturated red)
	B(r, Vector3(-0.25, 0.012, 0.25), Vector3(2.7, 0.024, 1.5), std(Color(0.42, 0.31, 0.27), 0.98))
	B(r, Vector3(-0.25, 0.02, 0.25), Vector3(2.45, 0.012, 1.28), M["rug_field"])
	B(r, Vector3(-0.25, 0.027, 0.25), Vector3(2.1, 0.006, 1.0), std(Color(0.5, 0.38, 0.32), 0.98))
	for i in range(7):
		B(r, Vector3(-1.15 + i * 0.3, 0.032, 0.25), Vector3(0.035, 0.005, 0.92), std(Color(0.58, 0.46, 0.38), 0.98))
	for i in range(3):
		B(r, Vector3(-0.25, 0.033, -0.05 + i * 0.3), Vector3(2.0, 0.005, 0.03), std(Color(0.46, 0.36, 0.31), 0.98))
	for i in range(9):  # fringe, muted
		B(r, Vector3(-1.45 + i * 0.3, 0.008, 1.06), Vector3(0.05, 0.006, 0.12), std(Color(0.62, 0.54, 0.44), 0.98))
	# side skirting + floor vent + framed prints (reverse/diagonal angles stay rich)
	B(r, Vector3(-2.98, 0.07, 0.4), Vector3(0.04, 0.14, 8.4), M["cream_d"])
	B(r, Vector3(2.98, 0.07, 0.4), Vector3(0.04, 0.14, 8.4), M["cream_d"])
	for i in range(5):
		B(r, Vector3(2.2, 0.012, -0.9 + i * 0.07), Vector3(0.34, 0.008, 0.035), M["steel_d"])
	B(r, Vector3(-2.97, 2.05, 0.9), Vector3(0.04, 0.85, 0.65), M["oak_dark"])
	B(r, Vector3(-2.945, 2.05, 0.9), Vector3(0.02, 0.74, 0.54), std(Color(0.55, 0.62, 0.58), 0.8))
	S(r, Vector3(-2.93, 2.22, 0.78), Vector3(0.03, 0.3, 0.3), std(Color(0.78, 0.62, 0.4), 0.8))
	B(r, Vector3(2.97, 2.1, -0.4), Vector3(0.04, 0.7, 0.55), M["oak_dark"])
	B(r, Vector3(2.945, 2.1, -0.4), Vector3(0.02, 0.6, 0.45), std(Color(0.62, 0.52, 0.42), 0.8))
	B(r, Vector3(2.93, 1.98, -0.4), Vector3(0.02, 0.3, 0.34), std(Color(0.4, 0.5, 0.48), 0.8))
	# wall clock (no numerals) + framed print
	C(r, Vector3(-1.7, 3.18, -2.58), 0.17, 0.035, M["white"], Vector3(90, 0, 0), 36)
	TOR(r, Vector3(-1.7, 3.18, -2.56), 0.155, 0.185, M["oak"], Vector3(90, 0, 0))
	B(r, Vector3(-1.7, 3.23, -2.55), Vector3(0.018, 0.11, 0.01), M["black"])
	B(r, Vector3(-1.65, 3.16, -2.55), Vector3(0.1, 0.016, 0.01), M["black"], Vector3(0, 0, -18))

func fridge() -> void:
	# stainless top-freezer (ref), lower door OPEN, cold interior
	var f := node3d(self, Vector3(-1.38, 0, -2.16), "Fridge")
	B(f, Vector3(0, 1.08, 0), Vector3(0.98, 2.16, 0.78), M["steel_d"])          # carcass
	B(f, Vector3(-0.5, 1.08, 0), Vector3(0.03, 2.16, 0.8), M["steel"])          # side skins
	B(f, Vector3(0.5, 1.08, 0), Vector3(0.03, 2.16, 0.8), M["steel"])
	B(f, Vector3(0, 2.18, 0), Vector3(1.0, 0.04, 0.82), M["steel"])
	# freezer door (closed, upper) + long chrome handle (ref)
	B(f, Vector3(0, 1.82, 0.41), Vector3(0.94, 0.68, 0.05), M["steel"], Vector3.ZERO, "FreezerDoor")
	B(f, Vector3(0, 1.47, 0.425), Vector3(0.94, 0.025, 0.02), M["black"])
	C(f, Vector3(0.36, 1.8, 0.47), 0.018, 0.52, M["chrome"])
	C(f, Vector3(0.36, 2.04, 0.445), 0.013, 0.07, M["chrome"], Vector3(90, 0, 0))
	C(f, Vector3(0.36, 1.56, 0.445), 0.013, 0.07, M["chrome"], Vector3(90, 0, 0))
	# lower cavity: recessed cold box, emissive strip
	var cold := emis(Color(0.72, 0.86, 0.98), 0.45)
	var cold_wall := std(Color(0.86, 0.93, 0.97), 0.5)
	B(f, Vector3(0, 0.76, 0.18), Vector3(0.86, 1.36, 0.04), cold, Vector3.ZERO, "FridgeCavityBack")
	B(f, Vector3(-0.44, 0.76, 0.3), Vector3(0.04, 1.36, 0.28), cold_wall)
	B(f, Vector3(0.44, 0.76, 0.3), Vector3(0.04, 1.36, 0.28), cold_wall)
	B(f, Vector3(0, 1.44, 0.3), Vector3(0.9, 0.04, 0.28), cold_wall)
	B(f, Vector3(0, 0.1, 0.3), Vector3(0.9, 0.05, 0.28), cold_wall)
	B(f, Vector3(0, 1.4, 0.42), Vector3(0.7, 0.025, 0.02), emis(Color(0.85, 0.95, 1.0), 1.15))
	for i in range(3):
		B(f, Vector3(0, 0.52 + i * 0.36, 0.32), Vector3(0.84, 0.018, 0.26), M["glass"])
	B(f, Vector3(-0.21, 0.27, 0.34), Vector3(0.4, 0.28, 0.24), std(Color(0.75, 0.88, 0.9, 0.55), 0.3))
	B(f, Vector3(0.21, 0.27, 0.34), Vector3(0.4, 0.28, 0.24), std(Color(0.75, 0.88, 0.9, 0.55), 0.3))
	S(f, Vector3(-0.21, 0.36, 0.38), Vector3(0.3, 0.16, 0.18), M["leaf_l"])
	S(f, Vector3(0.22, 0.35, 0.38), Vector3(0.26, 0.15, 0.17), std(Color(0.9, 0.55, 0.2), 0.7))
	# food: milk carton, bottles, jars, eggs, cheese, leftover bowl
	var foods := [Color(0.85, 0.3, 0.22), Color(0.95, 0.72, 0.28), Color(0.42, 0.68, 0.36), Color(0.92, 0.86, 0.62), Color(0.55, 0.35, 0.65)]
	B(f, Vector3(-0.3, 1.02, 0.34), Vector3(0.15, 0.27, 0.15), M["white"])
	B(f, Vector3(-0.3, 1.19, 0.34), Vector3(0.15, 0.07, 0.15), std(Color(0.3, 0.55, 0.8), 0.6), Vector3(0, 45, 0))
	for i in range(3):
		C(f, Vector3(-0.02 + i * 0.17, 1.0, 0.34), 0.05, 0.24, std(foods[i], 0.35))
		C(f, Vector3(-0.02 + i * 0.17, 1.15, 0.34), 0.028, 0.06, M["black"])
	for i in range(4):
		C(f, Vector3(-0.32 + i * 0.2, 0.66, 0.34), 0.065, 0.17, std(foods[(i + 2) % 5], 0.4))
		C(f, Vector3(-0.32 + i * 0.2, 0.765, 0.34), 0.068, 0.035, M["brass"])
	B(f, Vector3(0.24, 0.58, 0.36), Vector3(0.3, 0.05, 0.18), std(Color(0.85, 0.8, 0.7), 0.7))
	for ix in range(3):
		for iz in range(2):
			S(f, Vector3(0.15 + ix * 0.09, 0.64, 0.32 + iz * 0.08), Vector3(0.065, 0.08, 0.065), std(Color(0.96, 0.9, 0.8), 0.55))
	C(f, Vector3(-0.28, 1.3, 0.34), 0.11, 0.07, std(Color(0.8, 0.35, 0.25), 0.4), Vector3.ZERO, 28, 0.13)
	S(f, Vector3(-0.28, 1.35, 0.34), Vector3(0.2, 0.07, 0.2), std(Color(0.85, 0.62, 0.35), 0.8))
	B(f, Vector3(0.18, 1.28, 0.34), Vector3(0.26, 0.09, 0.16), std(Color(0.95, 0.78, 0.3), 0.6), Vector3(0, -12, 0))
	for i in range(6):
		B(f, Vector3(-0.35 + i * 0.14, 0.045, 0.4), Vector3(0.1, 0.05, 0.02), M["black"])
	# open lower door on hinge pivot, inner bins with bottles
	fridge_door = node3d(f, Vector3(-0.49, 0, 0.4), "FridgeDoorPivot")
	var d := fridge_door
	B(d, Vector3(0.47, 0.76, 0.03), Vector3(0.94, 1.4, 0.06), M["steel"], Vector3.ZERO, "FridgeDoor")
	B(d, Vector3(0.47, 0.76, -0.015), Vector3(0.84, 1.3, 0.03), cold_wall)
	C(d, Vector3(0.84, 1.05, 0.1), 0.018, 0.62, M["chrome"])
	for i in range(3):
		var y := 0.38 + i * 0.4
		B(d, Vector3(0.47, y, -0.09), Vector3(0.74, 0.05, 0.13), M["glass"])
		B(d, Vector3(0.47, y + 0.09, -0.15), Vector3(0.74, 0.16, 0.02), M["glass"])
		for j in range(3):
			C(d, Vector3(0.24 + j * 0.23, y + 0.13, -0.09), 0.045, 0.2, std(foods[(i + j) % 5], 0.35))
			C(d, Vector3(0.24 + j * 0.23, y + 0.25, -0.09), 0.024, 0.05, M["white"])
	# freezer-door bevel trim + badge + magnet notes (no readable text)
	B(f, Vector3(0, 2.135, 0.44), Vector3(0.86, 0.025, 0.015), M["chrome"])
	B(f, Vector3(0, 1.505, 0.44), Vector3(0.86, 0.025, 0.015), M["steel_d"])
	B(f, Vector3(-0.44, 1.82, 0.44), Vector3(0.025, 0.62, 0.015), M["chrome"])
	B(f, Vector3(-0.3, 2.02, 0.445), Vector3(0.16, 0.035, 0.012), M["steel_d"])
	var note_cols := [Color(0.85, 0.78, 0.55), Color(0.62, 0.72, 0.66), Color(0.82, 0.62, 0.55)]
	for i in range(3):
		B(f, Vector3(-0.32 + i * 0.2, 1.78 - (i % 2) * 0.14, 0.445), Vector3(0.13, 0.17, 0.008),
			std(note_cols[i], 0.9), Vector3(0, 0, -4 + i * 4))
		S(f, Vector3(-0.32 + i * 0.2, 1.845 - (i % 2) * 0.14, 0.455), Vector3(0.028, 0.028, 0.02),
			std([Color(0.75, 0.3, 0.25), Color(0.3, 0.5, 0.7), Color(0.85, 0.65, 0.25)][i], 0.4))
	omni(f, Vector3(0.1, 1.05, 0.75), Color(0.68, 0.86, 1.0), 0.42, 2.4)         # cold spill

func counter_run() -> void:
	var k := node3d(self, Vector3.ZERO, "Kitchen")
	# tile backsplash: dark grout backing + individual tiles, jittered depth/roughness
	B(k, Vector3(0.22, 1.32, -2.6), Vector3(2.5, 0.82, 0.03), std(Color(0.52, 0.5, 0.45), 0.9))
	for ix in range(16):
		for iy in range(5):
			var v := 0.92 + 0.1 * fmod(float(ix * 5 + iy * 11), 3.0) / 3.0
			var base := Color(0.5, 0.62, 0.57) if (ix + iy) % 4 != 0 else Color(0.8, 0.77, 0.68)
			if (ix * 5 + iy) % 17 == 6: base = Color(0.32, 0.48, 0.44)  # sparse deep accent
			B(k, Vector3(-0.92 + ix * 0.152, 1.02 + iy * 0.152,
				-2.575 + 0.0025 * fmod(float(ix * 3 + iy * 7), 3.0)), Vector3(0.138, 0.138, 0.02),
				std(Color(base.r * v, base.g * v, base.b * v), 0.24 + 0.06 * fmod(float(ix + iy * 2), 3.0)))
	# lower cabinets: cream slab doors/drawers, oak toe-kick + oak shadow-gap (kitchen ref)
	B(k, Vector3(0.22, 0.47, -2.26), Vector3(2.2, 0.86, 0.82), M["cream_d"])
	B(k, Vector3(0.22, 0.05, -2.2), Vector3(2.2, 0.1, 0.72), M["oak"])
	B(k, Vector3(0.22, 0.945, -2.24), Vector3(2.32, 0.06, 0.92), M["stone"], Vector3.ZERO, "Countertop")
	B(k, Vector3(0.22, 0.962, -1.795), Vector3(2.32, 0.018, 0.03), M["cream_l"])  # counter front bevel
	B(k, Vector3(0.22, 0.905, -1.81), Vector3(2.24, 0.03, 0.02), M["oak_dark"])   # shadow gap
	for i in range(3):
		var x := -0.5 + i * 0.72
		B(k, Vector3(x, 0.8, -1.835), Vector3(0.64, 0.16, 0.025), M["cream"])
		B(k, Vector3(x, 0.695, -1.83), Vector3(0.64, 0.025, 0.02), M["oak"])
		B(k, Vector3(x, 0.42, -1.835), Vector3(0.64, 0.52, 0.025), M["cream"])
		B(k, Vector3(x, 0.42, -1.822), Vector3(0.5, 0.4, 0.012), M["cream_d"])
		# bevel trim around inset panel (extra thin boxes catch the light)
		B(k, Vector3(x, 0.63, -1.818), Vector3(0.54, 0.02, 0.01), M["cream_l"])
		B(k, Vector3(x, 0.21, -1.818), Vector3(0.54, 0.02, 0.01), M["cream_d"])
		B(k, Vector3(x - 0.26, 0.42, -1.818), Vector3(0.02, 0.44, 0.01), M["cream_l"])
		B(k, Vector3(x + 0.26, 0.42, -1.818), Vector3(0.02, 0.44, 0.01), M["cream_d"])
		if i > 0:  # brass bar handles (bay 0 is the oven front)
			C(k, Vector3(x, 0.8, -1.79), 0.011, 0.3, M["brass"], Vector3(0, 0, 90))
			C(k, Vector3(x - 0.12, 0.8, -1.81), 0.009, 0.05, M["brass"], Vector3(90, 0, 0))
			C(k, Vector3(x + 0.12, 0.8, -1.81), 0.009, 0.05, M["brass"], Vector3(90, 0, 0))
			C(k, Vector3(x + 0.24, 0.52, -1.79), 0.011, 0.26, M["brass"])
			C(k, Vector3(x + 0.24, 0.42, -1.81), 0.009, 0.05, M["brass"], Vector3(90, 0, 0))
			C(k, Vector3(x + 0.24, 0.62, -1.81), 0.009, 0.05, M["brass"], Vector3(90, 0, 0))
	# oven front under stove (left bay) + handle + striped towel
	B(k, Vector3(-0.5, 0.44, -1.82), Vector3(0.62, 0.54, 0.03), M["black"])
	B(k, Vector3(-0.5, 0.48, -1.8), Vector3(0.48, 0.34, 0.015), M["glass_dark"])
	C(k, Vector3(-0.5, 0.76, -1.76), 0.016, 0.56, M["chrome"], Vector3(0, 0, 90))
	B(k, Vector3(-0.68, 0.56, -1.745), Vector3(0.17, 0.4, 0.015), M["linen"])
	B(k, Vector3(-0.68, 0.44, -1.735), Vector3(0.17, 0.035, 0.01), std(Color(0.72, 0.32, 0.24), 0.9))
	B(k, Vector3(-0.68, 0.5, -1.735), Vector3(0.17, 0.02, 0.01), std(Color(0.72, 0.32, 0.24), 0.9))
	# upper cabinets right (cream + oak under-trim) + soft under-light
	B(k, Vector3(1.0, 2.62, -2.38), Vector3(0.98, 1.05, 0.5), M["cream_d"])
	for i in range(2):
		B(k, Vector3(0.76 + i * 0.49, 2.62, -2.12), Vector3(0.44, 0.97, 0.025), M["cream"])
		B(k, Vector3(0.76 + i * 0.49, 2.62, -2.105), Vector3(0.34, 0.84, 0.01), M["cream_d"])
		B(k, Vector3(0.76 + i * 0.49, 3.05, -2.1), Vector3(0.38, 0.02, 0.01), M["cream_l"])
		B(k, Vector3(0.76 + i * 0.49, 2.19, -2.1), Vector3(0.38, 0.02, 0.01), M["cream_d"])
		C(k, Vector3(0.76 + i * 0.49, 2.22, -2.09), 0.012, 0.22, M["brass"], Vector3(0, 0, 90))
	B(k, Vector3(1.0, 2.08, -2.14), Vector3(0.98, 0.035, 0.04), M["oak"])
	B(k, Vector3(1.0, 2.055, -2.2), Vector3(0.9, 0.018, 0.05), emis(Color(1.0, 0.84, 0.6), 0.55))
	omni(k, Vector3(1.0, 1.95, -1.85), Color(1.0, 0.86, 0.64), 0.3, 2.6)
	# open oak shelves: jars, plates, bowls
	for sy in [2.18, 2.62]:
		B(k, Vector3(-0.8, sy, -2.42), Vector3(0.62, 0.04, 0.3), M["oak_light"])
		B(k, Vector3(-1.05, sy - 0.09, -2.5), Vector3(0.03, 0.16, 0.03), M["black"])
		B(k, Vector3(-0.55, sy - 0.09, -2.5), Vector3(0.03, 0.16, 0.03), M["black"])
	var jar_cols := [Color(0.88, 0.62, 0.3), Color(0.72, 0.34, 0.22), Color(0.55, 0.62, 0.38), Color(0.92, 0.84, 0.62)]
	for i in range(4):
		C(k, Vector3(-1.02 + i * 0.15, 2.32, -2.42), 0.062, 0.2, std(Color(jar_cols[i].r, jar_cols[i].g, jar_cols[i].b, 0.85), 0.25))
		C(k, Vector3(-1.02 + i * 0.15, 2.435, -2.42), 0.066, 0.035, M["oak"])
	for i in range(4):
		C(k, Vector3(-0.95, 2.66 + i * 0.028, -2.42), 0.11, 0.02, M["white"], Vector3.ZERO, 32, 0.085)
	for i in range(3):
		C(k, Vector3(-0.72 + i * 0.15, 2.7, -2.42), 0.045, 0.09, std([Color(0.45, 0.6, 0.66), Color(0.8, 0.45, 0.3), Color(0.6, 0.66, 0.45)][i], 0.4), Vector3.ZERO, 28, 0.075)
	# hanging rail + pans + utensils
	C(k, Vector3(0.05, 1.98, -2.5), 0.014, 0.85, M["chrome"], Vector3(0, 0, 90))
	for i in range(3):
		var x := -0.22 + i * 0.27
		C(k, Vector3(x, 1.78, -2.5), 0.105 - i * 0.012, 0.028, M["steel_d"], Vector3(90, 0, 0), 32)
		C(k, Vector3(x, 1.78, -2.478), 0.085 - i * 0.012, 0.012, M["black"], Vector3(90, 0, 0), 32)
		B(k, Vector3(x, 1.95, -2.5), Vector3(0.03, 0.14, 0.015), M["black"])
	for i in range(3):  # mugs hanging under lower shelf
		var mx := -0.98 + i * 0.18
		C(k, Vector3(mx, 2.145, -2.34), 0.008, 0.07, M["chrome"])
		C(k, Vector3(mx, 2.06, -2.34), 0.042, 0.1, std([Color(0.6, 0.42, 0.34), Color(0.42, 0.55, 0.58), Color(0.72, 0.64, 0.48)][i], 0.45), Vector3.ZERO, 24, 0.048)
	B(k, Vector3(0.38, 1.82, -2.5), Vector3(0.025, 0.3, 0.015), M["oak"])
	S(k, Vector3(0.38, 1.65, -2.5), Vector3(0.07, 0.1, 0.03), M["oak"])

func window_zone() -> void:
	var w := node3d(self, Vector3(-0.02, 2.62, -2.6), "Window")
	distant_city(w)  # in-world exterior: sky backdrop + rooftops + 30-floor tower
	B(w, Vector3(0, 0.6, 0.03), Vector3(1.18, 0.07, 0.07), M["cream"])
	B(w, Vector3(0, -0.6, 0.05), Vector3(1.24, 0.06, 0.14), M["cream"])
	B(w, Vector3(-0.56, 0, 0.03), Vector3(0.07, 1.26, 0.07), M["cream"])
	B(w, Vector3(0.56, 0, 0.03), Vector3(0.07, 1.26, 0.07), M["cream"])
	B(w, Vector3(0, 0, 0.035), Vector3(0.04, 1.16, 0.04), M["cream"])
	B(w, Vector3(0, 0.12, 0.035), Vector3(1.06, 0.04, 0.04), M["cream"])
	B(w, Vector3(0, 0, 0.045), Vector3(1.06, 1.16, 0.008), std(Color(0.8, 0.9, 0.96, 0.08), 0.08))
	C(w, Vector3(0, 0.7, 0.1), 0.016, 1.5, M["brass"], Vector3(0, 0, 90))
	S(w, Vector3(-0.76, 0.7, 0.1), Vector3(0.06, 0.06, 0.06), M["brass"])
	S(w, Vector3(0.76, 0.7, 0.1), Vector3(0.06, 0.06, 0.06), M["brass"])
	for side in [-1.0, 1.0]:
		for i in range(4):
			C(w, Vector3(side * (0.62 + i * 0.045), -0.02, 0.09 + (i % 2) * 0.025), 0.032, 1.42, M["curtain"], Vector3.ZERO, 14)
	for i in range(3):
		var x := -0.34 + i * 0.3
		C(w, Vector3(x, -0.515, 0.1), 0.042, 0.09, M["terra"], Vector3.ZERO, 20, 0.055)
		C(w, Vector3(x, -0.472, 0.1), 0.057, 0.018, M["terra"], Vector3.ZERO, 20)
		for j in range(11):
			var a := j * 0.57 + i * 1.3
			S(w, Vector3(x + cos(a) * 0.035, -0.435 + 0.025 * sin(j * 2.1), 0.1 + sin(a) * 0.035),
				Vector3(0.045, 0.07, 0.045), M["leaf"] if j % 2 == 0 else M["leaf_l"])
	omni(w, Vector3(0, 0, 0.55), Color(0.92, 0.96, 1.0), 0.24, 3.6)

func distant_city(w: Node3D) -> void:
	# Exterior set behind the real window opening (window node at (-0.02,2.62,-2.6)).
	# Forced-perspective depth layers: sky z-5.2, neighbours z-4.0/-4.3, hero tower
	# z-3.65 with 30 lit-window floors, rooftops below. Silhouette only — no cutaway
	# rooms, no dollhouse. Haze-desaturated materials = aerial perspective.
	var ext := node3d(w, Vector3.ZERO, "DistantCity")
	# v5 gradient sky: deep blue-grey top -> pale hazy horizon (no flat disc sun)
	B(ext, Vector3(0, 1.85, -2.6), Vector3(8.0, 2.6, 0.05), emis(Color(0.32, 0.44, 0.62), 0.15), Vector3.ZERO, "SkyBackdrop")
	B(ext, Vector3(0, 0.62, -2.58), Vector3(8.0, 1.1, 0.04), emis(Color(0.48, 0.58, 0.72), 0.15))
	B(ext, Vector3(0, 0.02, -2.56), Vector3(8.0, 0.55, 0.04), emis(Color(0.68, 0.68, 0.66), 0.14))
	B(ext, Vector3(0, -0.5, -2.55), Vector3(8.0, 1.2, 0.04), emis(Color(0.66, 0.56, 0.44), 0.12))
	S(ext, Vector3(-1.35, 1.12, -2.45), Vector3(0.3, 0.3, 0.05), emis(Color(0.92, 0.82, 0.64), 0.32))
	for ci in range(5):  # thin hazy cloud bands
		var cm := std(Color(0.88, 0.9, 0.92, 0.35), 1.0)
		cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var cloud := S(ext, Vector3(-1.6 + ci * 0.85, 1.25 - (ci % 2) * 0.38, -2.4),
			Vector3(0.85, 0.09, 0.05), cm)
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	B(ext, Vector3(0, -0.84, -1.55), Vector3(5.5, 0.05, 2.3), std(Color(0.42, 0.38, 0.34), 0.95), Vector3.ZERO, "DistantRooftops")
	var lit_warm := emis(Color(1.0, 0.76, 0.42), 0.85)
	var lit_cool := emis(Color(0.62, 0.78, 0.95), 0.55)
	var dark_win := std(Color(0.2, 0.27, 0.36), 0.55)
	# neighbour silhouettes (dimmer/hazier, fewer rows)
	var neigh := [[-0.62, -0.38, -1.45, 0.44, 0.92, 12], [1.02, -0.3, -1.72, 0.52, 1.08, 14],
		[-1.25, -0.52, -1.85, 0.5, 0.66, 8]]
	for nb in neigh:
		var nm := std(Color(0.52, 0.53, 0.54), 0.95)
		B(ext, Vector3(nb[0], nb[1], nb[2]), Vector3(nb[3], nb[4], 0.3), nm)
		B(ext, Vector3(nb[0], nb[1] + nb[4] * 0.5 + 0.02, nb[2]), Vector3(nb[3] + 0.04, 0.04, 0.34), nm)
		for row in range(int(nb[5])):
			for col in range(3):
				var m: Material = lit_warm if (row * 5 + col * 3) % 6 == 0 else dark_win
				B(ext, Vector3(nb[0] - nb[3] * 0.3 + col * nb[3] * 0.3,
					nb[1] - nb[4] * 0.42 + row * (nb[4] * 0.84 / nb[5]), nb[2] + 0.156),
					Vector3(0.055, 0.032, 0.012), m)
	# hero 30-floor tower: body + side depth + parapet + tank + antenna/beacon
	var tw := node3d(ext, Vector3(0.3, -0.02, -1.05), "DistantTower30")
	tw.scale = Vector3(1.22, 1.14, 1.0)
	var tw_mat := std(Color(0.56, 0.55, 0.52), 0.95)
	var tw_side := std(Color(0.46, 0.46, 0.46), 0.95)
	B(tw, Vector3(0, 0, 0), Vector3(0.36, 1.5, 0.24), tw_mat, Vector3.ZERO, "Tower30Body")
	B(tw, Vector3(0.185, 0, -0.02), Vector3(0.015, 1.5, 0.2), tw_side)
	B(tw, Vector3(0, 0.77, 0), Vector3(0.4, 0.045, 0.28), tw_side)
	B(tw, Vector3(0, -0.77, 0.02), Vector3(0.44, 0.06, 0.32), tw_side)
	C(tw, Vector3(-0.09, 0.86, -0.03), 0.055, 0.13, std(Color(0.45, 0.42, 0.4), 0.9), Vector3.ZERO, 18)
	C(tw, Vector3(0.1, 0.95, -0.03), 0.006, 0.34, M["black"])
	S(tw, Vector3(0.1, 1.13, -0.03), Vector3(0.026, 0.026, 0.026), emis(Color(0.95, 0.3, 0.22), 1.1))
	for floor_i in range(30):
		var y := -0.725 + floor_i * 0.05
		B(tw, Vector3(0, y - 0.024, 0.122), Vector3(0.36, 0.006, 0.008), tw_side)  # floor band
		for col in range(4):
			var pick := (floor_i * 7 + col * 3) % 9
			var m: Material = lit_warm if pick < 3 else (lit_cool if pick == 5 else dark_win)
			B(tw, Vector3(-0.135 + col * 0.09, y, 0.126), Vector3(0.052, 0.03, 0.012), m)
		var sm: Material = lit_warm if floor_i % 4 == 1 else dark_win
		B(tw, Vector3(0.196, y, 0.0), Vector3(0.012, 0.03, 0.08), sm)  # side-face windows
	var haze := std(Color(0.62, 0.7, 0.82, 0.09), 1.0)
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var hz := B(ext, Vector3(0.15, 0.15, -0.72), Vector3(2.6, 2.2, 0.02), haze, Vector3.ZERO, "AerialHaze")
	hz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# v7 mid-depth tower left + far slab right: 3 parallax planes
	var tw2 := node3d(ext, Vector3(-0.78, -0.28, -1.6), "MidTower")
	B(tw2, Vector3(0, 0, 0), Vector3(0.4, 1.15, 0.26), std(Color(0.5, 0.52, 0.54), 0.95))
	B(tw2, Vector3(0, 0.6, 0), Vector3(0.44, 0.04, 0.3), std(Color(0.44, 0.45, 0.47), 0.95))
	for fl in range(18):
		for col in range(4):
			var mm: Material = lit_warm if (fl * 3 + col) % 7 == 0 else dark_win
			B(tw2, Vector3(-0.14 + col * 0.09, -0.5 + fl * 0.058, 0.136), Vector3(0.05, 0.03, 0.012), mm)
	B(ext, Vector3(1.55, -0.1, -2.1), Vector3(0.55, 1.5, 0.3), std(Color(0.58, 0.6, 0.62), 0.95))
	# rooftop clutter + street trees at tower base
	for i in range(4):
		B(ext, Vector3(-0.9 + i * 0.55, -0.76, -1.25 - (i % 2) * 0.35),
			Vector3(0.16, 0.1, 0.16), std(Color(0.48, 0.45, 0.42), 0.9))
	for i in range(3):
		S(ext, Vector3(0.05 + i * 0.34, -0.72, -0.78), Vector3(0.2, 0.24, 0.2),
			std(Color(0.3, 0.42, 0.3), 0.95))

func microwave() -> void:
	# HERO appliance (ref): stainless body, black door, dark glass, right panel + dial
	var mw := node3d(self, Vector3(0.72, 0.975, -2.3), "Microwave")
	# body as SHELL (not solid) so cavity/turntable/food are truly visible
	B(mw, Vector3(0, 0.655, 0), Vector3(1.14, 0.05, 0.7), M["steel"], Vector3.ZERO, "MicrowaveBody")
	B(mw, Vector3(0, 0.025, 0), Vector3(1.14, 0.05, 0.7), M["steel_d"])
	B(mw, Vector3(-0.55, 0.34, 0), Vector3(0.04, 0.68, 0.7), M["steel"])
	B(mw, Vector3(0.55, 0.34, 0), Vector3(0.04, 0.68, 0.7), M["steel"])
	B(mw, Vector3(0, 0.34, -0.33), Vector3(1.14, 0.68, 0.04), M["steel_d"])
	B(mw, Vector3(0.285, 0.34, 0.34), Vector3(0.07, 0.68, 0.03), M["steel"])  # front filler door|panel
	B(mw, Vector3(-0.13, 0.655, 0.34), Vector3(0.84, 0.05, 0.03), M["steel"])
	B(mw, Vector3(0, 0.695, 0), Vector3(1.16, 0.03, 0.72), M["chrome"])
	B(mw, Vector3(0, 0.02, 0.3), Vector3(1.1, 0.045, 0.06), M["black"])
	for fx in [-0.48, 0.48]:
		C(mw, Vector3(fx, -0.005, 0.26), 0.035, 0.03, M["black"])
	for ix in range(4):
		for iy in range(3):
			B(mw, Vector3(-0.575, 0.16 + iy * 0.07, -0.12 + ix * 0.09), Vector3(0.012, 0.035, 0.045), M["black"])
	# cavity (visible through glass / when door opens): warm walls, light, turntable
	var cav := node3d(mw, Vector3(-0.13, 0, 0), "Cavity")
	var cav_wall := std(Color(0.88, 0.84, 0.78), 0.55)
	B(cav, Vector3(0, 0.34, -0.2), Vector3(0.72, 0.54, 0.03), emis(Color(0.98, 0.8, 0.55), 0.42), Vector3.ZERO, "CavityBack")
	B(cav, Vector3(-0.37, 0.34, 0.02), Vector3(0.03, 0.54, 0.46), cav_wall)
	B(cav, Vector3(0.37, 0.34, 0.02), Vector3(0.03, 0.54, 0.46), cav_wall)
	B(cav, Vector3(0, 0.62, 0.02), Vector3(0.76, 0.03, 0.46), cav_wall)
	B(cav, Vector3(0, 0.065, 0.02), Vector3(0.76, 0.03, 0.46), cav_wall)
	B(cav, Vector3(0.34, 0.52, 0.1), Vector3(0.02, 0.12, 0.18), emis(Color(1.0, 0.82, 0.5), 1.25))
	B(cav, Vector3(-0.34, 0.34, -0.05), Vector3(0.015, 0.3, 0.3), std(Color(0.78, 0.72, 0.62), 0.7))
	turntable = node3d(cav, Vector3(0, 0.09, 0.05), "Turntable")
	C(turntable, Vector3(0, 0.012, 0), 0.27, 0.022, std(Color(0.85, 0.9, 0.92, 0.55), 0.15), Vector3.ZERO, 40)
	TOR(turntable, Vector3(0, -0.012, 0), 0.17, 0.2, M["cream_d"])
	for i in range(3):
		var a := i * TAU / 3.0
		S(turntable, Vector3(cos(a) * 0.185, -0.02, sin(a) * 0.185), Vector3(0.045, 0.045, 0.045), M["white"])
	C(turntable, Vector3(0, 0.045, 0), 0.17, 0.03, M["white"], Vector3.ZERO, 36, 0.2)
	S(turntable, Vector3(0, 0.14, 0), Vector3(0.34, 0.22, 0.29), std(Color(0.8, 0.5, 0.24), 0.35))
	S(turntable, Vector3(-0.05, 0.19, 0.03), Vector3(0.18, 0.1, 0.15), std(Color(0.85, 0.58, 0.3), 0.3))
	S(turntable, Vector3(0.08, 0.17, -0.04), Vector3(0.13, 0.09, 0.12), std(Color(0.6, 0.34, 0.16), 0.4))
	mw_cavity_light = omni(cav, Vector3(0.15, 0.42, 0.3), Color(1.0, 0.72, 0.38), 0.22, 1.5)
	# door on hinge pivot (closed in hero): black frame, mesh glass, chrome handle
	mw_door = node3d(mw, Vector3(-0.55, 0, 0.36), "MicrowaveDoorPivot")
	var d := mw_door
	B(d, Vector3(0.42, 0.615, 0.0), Vector3(0.84, 0.07, 0.045), M["black"], Vector3.ZERO, "MicrowaveDoor")
	B(d, Vector3(0.42, 0.065, 0.0), Vector3(0.84, 0.07, 0.045), M["black"])
	B(d, Vector3(0.035, 0.34, 0.0), Vector3(0.07, 0.62, 0.045), M["black"])
	B(d, Vector3(0.805, 0.34, 0.0), Vector3(0.07, 0.62, 0.045), M["black"])
	B(d, Vector3(0.42, 0.34, 0.01), Vector3(0.7, 0.48, 0.01), std(Color(0.08, 0.09, 0.11, 0.34), 0.12, 0.3), Vector3.ZERO, "DoorGlass")
	for ix in range(13):
		for iy in range(8):
			B(d, Vector3(0.12 + ix * 0.05, 0.155 + iy * 0.052, 0.02), Vector3(0.012, 0.012, 0.004),
				std(Color(0.16, 0.16, 0.18), 0.6))
	B(d, Vector3(0.42, 0.34, -0.025), Vector3(0.7, 0.48, 0.008), std(Color(0.2, 0.2, 0.22, 0.18), 0.4))
	# door-frame bevel strips (chrome catch-light on the black frame edges)
	B(d, Vector3(0.42, 0.652, 0.024), Vector3(0.84, 0.014, 0.01), M["chrome"])
	B(d, Vector3(0.42, 0.028, 0.024), Vector3(0.84, 0.014, 0.01), M["steel_d"])
	B(d, Vector3(0.008, 0.34, 0.024), Vector3(0.014, 0.62, 0.01), M["chrome"])
	for i in range(5):  # top vent slots
		B(mw, Vector3(-0.35 + i * 0.16, 0.712, -0.12), Vector3(0.09, 0.008, 0.3), M["black"])
	C(d, Vector3(0.8, 0.34, 0.09), 0.024, 0.52, M["chrome"])
	C(d, Vector3(0.8, 0.58, 0.04), 0.014, 0.08, M["chrome"], Vector3(90, 0, 0))
	C(d, Vector3(0.8, 0.1, 0.04), 0.014, 0.08, M["chrome"], Vector3(90, 0, 0))
	# control panel (right, ref): black display, dial, button column — no readable text
	var cp := node3d(mw, Vector3(0.44, 0, 0.355), "ControlPanel")
	B(cp, Vector3(0, 0.34, 0), Vector3(0.24, 0.62, 0.03), M["steel"])
	B(cp, Vector3(0, 0.545, 0.02), Vector3(0.17, 0.11, 0.015), M["black"])
	for i in range(4):
		B(cp, Vector3(-0.055 + i * 0.037, 0.545, 0.03), Vector3(0.024, 0.05, 0.006), emis(Color(0.45, 0.95, 0.8), 1.15))
	C(cp, Vector3(0, 0.36, 0.035), 0.062, 0.045, M["black"], Vector3(90, 0, 0), 36)
	TOR(cp, Vector3(0, 0.36, 0.055), 0.05, 0.066, M["chrome"], Vector3(90, 0, 0))
	for i in range(12):  # dial knurl ticks
		var a := i * TAU / 12.0
		B(cp, Vector3(cos(a) * 0.072, 0.36 + sin(a) * 0.072, 0.04), Vector3(0.008, 0.016, 0.01),
			M["steel_d"], Vector3(0, 0, rad_to_deg(a) - 90.0))
	mw_dial = node3d(cp, Vector3(0, 0.36, 0.062), "DialIndicator")
	B(mw_dial, Vector3(0, 0.045, 0), Vector3(0.012, 0.03, 0.008), emis(Color(1.0, 0.6, 0.25), 1.0))
	for i in range(4):
		C(cp, Vector3(0, 0.24 - i * 0.062, 0.025), 0.021, 0.02, M["black"], Vector3(90, 0, 0), 24)
		B(cp, Vector3(-0.045, 0.24 - i * 0.062, 0.028), Vector3(0.02, 0.008, 0.006),
			emis(Color(0.7, 0.85, 0.8), 0.5))  # abstract tick, no readable text
	# press target = button row 2 (world y 1.153): chrome ring the hand lands on
	TOR(cp, Vector3(0, 0.178, 0.04), 0.025, 0.033, M["chrome"], Vector3(90, 0, 0))
	mw_panel_light = omni(mw, Vector3(-0.1, 0.4, 0.85), Color(1.0, 0.7, 0.4), 0.32, 1.9)

func props() -> void:
	var k := node3d(self, Vector3.ZERO, "CounterProps")
	B(k, Vector3(-0.5, 0.982, -2.26), Vector3(0.68, 0.025, 0.62), M["black"])
	for dx in [-0.17, 0.17]:
		for dz in [-0.15, 0.15]:
			C(k, Vector3(-0.5 + dx, 0.998, -2.26 + dz), 0.1, 0.012, M["steel_d"], Vector3.ZERO, 32)
			TOR(k, Vector3(-0.5 + dx, 1.0, -2.26 + dz), 0.055, 0.075, std(Color(0.55, 0.3, 0.2), 0.6))
	S(k, Vector3(-0.66, 1.09, -2.4), Vector3(0.24, 0.21, 0.24), M["steel"])       # kettle
	C(k, Vector3(-0.66, 1.21, -2.4), 0.045, 0.05, M["black"])
	C(k, Vector3(-0.55, 1.12, -2.32), 0.028, 0.16, M["steel"], Vector3(50, 0, -40))
	TOR(k, Vector3(-0.66, 1.16, -2.4), 0.085, 0.105, M["black"], Vector3(0, 90, 0))
	C(k, Vector3(-0.33, 1.06, -2.12), 0.13, 0.13, M["steel_d"], Vector3.ZERO, 32)  # pot
	C(k, Vector3(-0.33, 1.135, -2.12), 0.135, 0.025, M["steel"], Vector3.ZERO, 32, 0.1)
	S(k, Vector3(-0.33, 1.17, -2.12), Vector3(0.05, 0.05, 0.05), M["black"])
	add_steam(Vector3(-0.33, 1.24, -2.12), 0.05)
	# sink right end + gooseneck faucet
	B(k, Vector3(1.12, 0.965, -2.24), Vector3(0.34, 0.03, 0.5), M["steel_d"])
	B(k, Vector3(1.12, 0.95, -2.24), Vector3(0.28, 0.05, 0.42), std(Color(0.25, 0.27, 0.3), 0.35, 0.6))
	C(k, Vector3(1.12, 1.12, -2.46), 0.022, 0.3, M["chrome"])
	C(k, Vector3(1.12, 1.27, -2.36), 0.02, 0.24, M["chrome"], Vector3(90, 0, 0))
	C(k, Vector3(1.12, 1.2, -2.25), 0.018, 0.13, M["chrome"])
	B(k, Vector3(1.2, 1.02, -2.46), Vector3(0.12, 0.025, 0.03), M["chrome"])
	# cutting board + bread + knife
	B(k, Vector3(-0.86, 1.06, -2.42), Vector3(0.3, 0.42, 0.03), M["oak"], Vector3(-12, 8, 0))
	B(k, Vector3(-0.82, 0.995, -2.08), Vector3(0.36, 0.03, 0.24), M["oak"])
	S(k, Vector3(-0.86, 1.06, -2.08), Vector3(0.26, 0.15, 0.17), std(Color(0.82, 0.6, 0.34), 0.85))
	B(k, Vector3(-0.68, 1.03, -2.04), Vector3(0.2, 0.012, 0.035), M["chrome"], Vector3(0, -25, 0))
	B(k, Vector3(-0.58, 1.03, -1.99), Vector3(0.11, 0.025, 0.03), M["black"], Vector3(0, -25, 0))
	B(k, Vector3(0.02, 1.08, -2.48), Vector3(0.16, 0.24, 0.14), M["oak"], Vector3(0, 0, -8))
	for i in range(3):
		B(k, Vector3(-0.02 + i * 0.045, 1.26, -2.48), Vector3(0.025, 0.13, 0.03), M["black"], Vector3(0, 0, -8))
	for i in range(2):
		C(k, Vector3(1.3 + i * 0.11, 1.09, -2.48), 0.04, 0.24, std(Color(0.35, 0.5, 0.22, 0.9) if i == 0 else Color(0.75, 0.55, 0.2, 0.9), 0.2))
		C(k, Vector3(1.3 + i * 0.11, 1.24, -2.48), 0.016, 0.07, M["black"])
	C(k, Vector3(-0.08, 1.0, -1.92), 0.09, 0.07, M["brass"], Vector3.ZERO, 32, 0.16)
	var fruit := [Color(0.72, 0.46, 0.2), Color(0.62, 0.26, 0.22), Color(0.78, 0.66, 0.34), Color(0.46, 0.58, 0.32)]
	for i in range(6):
		S(k, Vector3(-0.15 + (i % 3) * 0.08, 1.06 + (i / 3) * 0.07, -1.94 + (i % 2) * 0.06),
			Vector3(0.08, 0.08, 0.08), std(fruit[i % 4], 0.68))
	C(k, Vector3(0.34, 1.03, -1.9), 0.055, 0.11, std(Color(0.78, 0.32, 0.26), 0.4), Vector3.ZERO, 28, 0.062)
	TOR(k, Vector3(0.405, 1.03, -1.9), 0.028, 0.045, std(Color(0.78, 0.32, 0.26), 0.4), Vector3(0, 90, 0))
	add_steam(Vector3(0.34, 1.13, -1.9), 0.035)
	B(k, Vector3(-0.88, 1.06, -1.98), Vector3(0.24, 0.17, 0.16), M["steel"])      # toaster
	B(k, Vector3(-0.88, 1.15, -1.98), Vector3(0.16, 0.015, 0.05), M["black"])
	S(k, Vector3(-0.9, 1.19, -1.98), Vector3(0.13, 0.11, 0.035), std(Color(0.88, 0.68, 0.42), 0.9))
	C(k, Vector3(0.12, 1.1, -2.5), 0.065, 0.26, M["white"], Vector3.ZERO, 28)
	C(k, Vector3(0.12, 0.985, -2.5), 0.09, 0.025, M["oak"], Vector3.ZERO, 28)
	B(k, Vector3(1.32, 1.12, -2.05), Vector3(0.26, 0.34, 0.025), std(Color(0.62, 0.3, 0.24), 0.7), Vector3(-18, -14, 0))
	B(k, Vector3(1.315, 1.12, -2.035), Vector3(0.21, 0.29, 0.012), M["linen"], Vector3(-18, -14, 0))
	# floor plant + fruit basket
	C(k, Vector3(-2.35, 0.22, -1.5), 0.24, 0.44, M["terra"], Vector3.ZERO, 28, 0.3)
	C(k, Vector3(-2.35, 0.62, -1.5), 0.035, 0.5, std(Color(0.4, 0.3, 0.2), 0.9))
	for i in range(9):
		var a := i * 0.7
		S(k, Vector3(-2.35 + cos(a) * 0.24, 0.95 + 0.14 * sin(i * 1.7), -1.5 + sin(a) * 0.24),
			Vector3(0.34, 0.2, 0.34), M["leaf"] if i % 2 == 0 else M["leaf_l"])
	C(k, Vector3(-2.3, 0.16, -0.55), 0.26, 0.32, M["oak"], Vector3.ZERO, 24, 0.3)
	for i in range(4):
		S(k, Vector3(-2.42 + (i % 2) * 0.22, 0.36, -0.62 + (i / 2) * 0.16), Vector3(0.17, 0.17, 0.17), std(fruit[i], 0.6))

	# --- richer dressing: radio, utensil crock, sink plates/soap, trailing plant ---
	B(k, Vector3(-1.62, 2.3, -2.2), Vector3(0.3, 0.18, 0.12), M["oak_dark"])  # radio on fridge top
	C(k, Vector3(-1.69, 2.3, -2.135), 0.055, 0.015, M["black"], Vector3(90, 0, 0), 28)
	C(k, Vector3(-1.55, 2.3, -2.135), 0.03, 0.02, M["brass"], Vector3(90, 0, 0), 24)
	C(k, Vector3(-1.5, 2.51, -2.24), 0.005, 0.34, M["chrome"], Vector3(0, 0, -24))
	C(k, Vector3(-0.09, 1.05, -2.52), 0.06, 0.15, std(Color(0.55, 0.6, 0.58), 0.5), Vector3.ZERO, 24, 0.068)
	for i in range(3):
		B(k, Vector3(-0.12 + i * 0.035, 1.2, -2.52), Vector3(0.018, 0.2, 0.018), M["oak_light"],
			Vector3(0, 0, -8 + i * 8))
	for i in range(3):  # plates drying in the sink
		C(k, Vector3(1.05 + i * 0.07, 1.0, -2.24), 0.1, 0.014, M["white"], Vector3(72, 0, -10 + i * 8), 32, 0.07)
	C(k, Vector3(0.98, 1.05, -1.96), 0.032, 0.15, std(Color(0.5, 0.66, 0.6, 0.9), 0.3), Vector3.ZERO, 20)
	C(k, Vector3(0.98, 1.145, -1.96), 0.012, 0.045, M["chrome"])
	B(k, Vector3(1.3, 0.99, -2.0), Vector3(0.11, 0.035, 0.07), std(Color(0.8, 0.68, 0.32), 0.95), Vector3(0, 18, 0))
	for i in range(2):
		C(k, Vector3(-0.3 + i * 0.09, 1.03, -1.9), 0.026, 0.09,
			std(Color(0.88, 0.86, 0.8) if i == 0 else Color(0.25, 0.24, 0.24), 0.5), Vector3.ZERO, 18)
	C(k, Vector3(1.28, 3.215, -2.32), 0.09, 0.14, M["terra"], Vector3.ZERO, 24, 0.11)
	for i in range(7):
		S(k, Vector3(1.38 + 0.05 * sin(i * 1.9), 3.1 - i * 0.13, -2.02 + 0.04 * cos(i * 2.3)),
			Vector3(0.13, 0.16, 0.13), M["leaf"] if i % 2 == 0 else M["leaf_l"])
	# floor dressing clear of the walk path: pedal bin, broom, cat bowl, step stool
	C(k, Vector3(2.55, 0.3, -2.15), 0.17, 0.6, M["steel"], Vector3.ZERO, 28, 0.15)
	C(k, Vector3(2.55, 0.615, -2.15), 0.165, 0.03, M["steel_d"], Vector3.ZERO, 28)
	B(k, Vector3(2.55, 0.035, -1.93), Vector3(0.14, 0.025, 0.09), M["black"])
	soft_shadow(k, Vector3(2.55, 0.006, -2.12), 0.24, 0.2, 0.3)
	C(k, Vector3(2.82, 0.75, -2.42), 0.016, 1.35, M["oak_light"], Vector3(0, 0, 9))
	B(k, Vector3(2.72, 0.14, -2.42), Vector3(0.07, 0.28, 0.16), std(Color(0.72, 0.6, 0.38), 0.95), Vector3(0, 0, 9))
	C(k, Vector3(-2.55, 0.045, 0.4), 0.13, 0.07, std(Color(0.6, 0.38, 0.3), 0.5), Vector3.ZERO, 28, 0.16)
	C(k, Vector3(-2.55, 0.075, 0.4), 0.11, 0.02, std(Color(0.55, 0.42, 0.28), 0.8), Vector3.ZERO, 28)
	B(k, Vector3(-2.5, 0.34, -2.35), Vector3(0.42, 0.04, 0.32), M["oak_light"])
	B(k, Vector3(-2.5, 0.17, -2.22), Vector3(0.42, 0.04, 0.2), M["oak"])
	for sx in [-2.66, -2.34]:
		B(k, Vector3(sx, 0.17, -2.35), Vector3(0.04, 0.34, 0.3), M["oak_dark"])
	soft_shadow(k, Vector3(-2.35, 0.006, -1.5), 0.36, 0.3, 0.32)
	soft_shadow(k, Vector3(-2.3, 0.006, -0.55), 0.38, 0.32, 0.3)

func real_model(path: String, pos: Vector3, rot_y := 0.0, scl := 1.0) -> void:
	if not ResourceLoader.exists(path):
		push_warning("REAL MODEL MISSING " + path); return
	var ps: PackedScene = load(path)
	var inst: Node3D = ps.instantiate()
	inst.position = pos; inst.rotation_degrees.y = rot_y; inst.scale = Vector3.ONE * scl
	add_child(inst)

func real_props() -> void:
	# Real CC0 Poly Haven models (fetched in CI via ci/assets.txt, license CC0),
	# replacing cartoon-procedural read: kettle, brass pot, bowl+fruit, board,
	# windowsill plant, foreground dining chair for staging depth.
	var b := "res://assets/models/"
	real_model(b + "vintage_electric_kettle/vintage_electric_kettle_1k.gltf", Vector3(-0.66, 0.995, -2.4), 24.0, 0.95)
	real_model(b + "brass_pot_01/brass_pot_01_1k.gltf", Vector3(-1.14, 0.995, -2.08), 0.0, 1.0)
	real_model(b + "wooden_bowl_02/wooden_bowl_02_1k.gltf", Vector3(-0.08, 0.995, -1.92), 0.0, 1.15)
	real_model(b + "food_apple_01/food_apple_01_1k.gltf", Vector3(-0.14, 1.06, -1.94), 40.0, 1.0)
	real_model(b + "food_apple_01/food_apple_01_1k.gltf", Vector3(-0.02, 1.06, -1.9), 160.0, 0.92)
	real_model(b + "lemon/lemon_1k.gltf", Vector3(-0.08, 1.1, -1.98), 70.0, 1.0)
	real_model(b + "wooden_cutting_board/wooden_cutting_board_1k.gltf", Vector3(0.22, 0.995, -2.44), -18.0, 1.0)
	real_model(b + "potted_plant_04/potted_plant_04_1k.gltf", Vector3(0.34, 2.02, -2.5), 0.0, 0.9)
	real_model(b + "dining_chair_02/dining_chair_02_1k.gltf", Vector3(2.25, 0.0, 0.95), -128.0, 1.0)
	soft_shadow(self, Vector3(2.25, 0.006, 0.95), 0.34, 0.3, 0.3)

func add_steam(pos: Vector3, r: float) -> void:
	for i in range(3):
		var sm := std(Color(1, 1, 1, 0.1 - i * 0.025), 1.0)
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var s := S(self, pos + Vector3(0.02 * sin(i * 2.2), i * 0.09, 0), Vector3(r * 1.6, r * 2.2, r * 1.6), sm)
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		steam_nodes.append(s)

func building30() -> void:
	# 30-floor cutaway tower (ref: beige slab) as transition zone, frame right.
	# Warm lower/edge rooms, cold blue middle rooms — literal story analogy.
	# Camera can push into Building30Cutaway to fill frame for the analogy beat.
	var b := node3d(self, Vector3(4.6, 0, -1.62), "Building30Cutaway")
	building_street(b)
	B(b, Vector3(0, 1.58, -0.16), Vector3(0.66, 3.16, 0.3), M["tower"], Vector3.ZERO, "TowerBody")
	B(b, Vector3(0, 1.58, 0.005), Vector3(0.56, 3.02, 0.03), std(Color(0.42, 0.38, 0.32), 0.9), Vector3.ZERO, "CutawayBack")
	B(b, Vector3(-0.315, 1.58, 0.03), Vector3(0.05, 3.16, 0.1), M["tower"])
	B(b, Vector3(0.315, 1.58, 0.03), Vector3(0.05, 3.16, 0.1), M["tower"])
	B(b, Vector3(0, 3.2, -0.1), Vector3(0.72, 0.09, 0.48), M["tower"])
	C(b, Vector3(0.16, 3.36, -0.18), 0.11, 0.24, M["steel_d"], Vector3.ZERO, 20)
	B(b, Vector3(-0.16, 3.3, -0.18), Vector3(0.2, 0.12, 0.24), M["cream_d"])
	var warm := emis(Color(1.0, 0.76, 0.42), 1.0)
	var warm_dim := emis(Color(0.92, 0.66, 0.38), 0.65)
	var cold := emis(Color(0.45, 0.68, 1.0), 0.72)
	var dark := std(Color(0.16, 0.2, 0.28), 0.7)
	for floor_i in range(30):
		var y := 0.16 + floor_i * 0.099
		B(b, Vector3(0, y - 0.045, 0.03), Vector3(0.58, 0.012, 0.06), std(Color(0.72, 0.62, 0.48), 0.85))
		for col in range(3):
			var x := -0.19 + col * 0.19
			var mat: Material
			if floor_i < 5: mat = warm
			elif floor_i >= 24: mat = warm_dim
			elif col == 1: mat = cold if floor_i % 3 != 0 else dark
			else: mat = warm_dim if floor_i % 2 == 0 else dark
			B(b, Vector3(x, y, 0.03), Vector3(0.155, 0.078, 0.02), mat)
			B(b, Vector3(x, y, 0.042), Vector3(0.014, 0.068, 0.008), M["black"])
		if floor_i % 5 == 2:
			var sofa_c := Color(0.62, 0.34, 0.26) if floor_i < 10 else Color(0.34, 0.44, 0.58)
			B(b, Vector3(0, y - 0.02, 0.075), Vector3(0.16, 0.045, 0.05), std(sofa_c, 0.9))
			B(b, Vector3(0, y + 0.012, 0.055), Vector3(0.16, 0.05, 0.02), std(sofa_c, 0.9))
			if floor_i < 10:
				S(b, Vector3(0.19, y + 0.01, 0.07), Vector3(0.045, 0.045, 0.045), emis(Color(1.0, 0.82, 0.5), 1.6))
	for floor_i in range(30):
		var y := 0.16 + floor_i * 0.099
		B(b, Vector3(0.335, y, -0.16), Vector3(0.012, 0.06, 0.11),
			emis(Color(1.0, 0.76, 0.42), 0.8) if floor_i < 6 else std(Color(0.3, 0.42, 0.55), 0.6))
	B(b, Vector3(0, 0.17, 0.16), Vector3(0.44, 0.035, 0.3), M["steel_d"])          # entrance canopy
	B(b, Vector3(-0.1, 0.085, 0.06), Vector3(0.17, 0.17, 0.02), emis(Color(1.0, 0.8, 0.5), 1.0))
	B(b, Vector3(0.1, 0.085, 0.06), Vector3(0.17, 0.17, 0.02), emis(Color(1.0, 0.8, 0.5), 1.0))
	B(b, Vector3(0, 0.025, 0.24), Vector3(0.56, 0.05, 0.3), M["cream_d"])
	B(b, Vector3(0, 0.008, 0.36), Vector3(0.66, 0.018, 0.34), std(Color(0.62, 0.6, 0.56), 0.9))
	for sx in [-0.42, 0.42]:
		B(b, Vector3(sx, 0.07, 0.2), Vector3(0.14, 0.14, 0.2), M["terra"])
		S(b, Vector3(sx, 0.2, 0.2), Vector3(0.18, 0.16, 0.18), M["leaf"])
	omni(b, Vector3(0, 0.5, 0.55), Color(1.0, 0.78, 0.48), 0.45, 1.8)
	omni(b, Vector3(0, 1.7, 0.5), Color(0.62, 0.76, 0.98), 0.35, 1.8)

	# resident floor 20 on sofa, cold blue; wave rings hitting lower floors
	resident = node3d(b, Vector3(0, 2.0, 0.09), "Resident20")
	resident.scale = Vector3.ONE * 1.7
	B(resident, Vector3(0, -0.035, -0.01), Vector3(0.17, 0.045, 0.05), std(Color(0.3, 0.42, 0.58), 0.9))
	B(resident, Vector3(0, 0.005, -0.035), Vector3(0.17, 0.06, 0.02), std(Color(0.3, 0.42, 0.58), 0.9))
	S(resident, Vector3(0, 0.035, 0.01), Vector3(0.075, 0.09, 0.06), std(Color(0.25, 0.38, 0.62), 0.85))
	S(resident, Vector3(0, 0.105, 0.01), Vector3(0.062, 0.062, 0.062), std(Color(0.92, 0.92, 0.9), 0.6))
	B(resident, Vector3(0, 0.01, 0.045), Vector3(0.13, 0.09, 0.03), std(Color(0.55, 0.62, 0.78), 0.95), Vector3(0, 0, 4))
	for i in range(3):
		var wm := StandardMaterial3D.new()
		wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wm.albedo_color = Color(1.0, 0.62, 0.2, 0.55)
		wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wm.emission_enabled = true
		wm.emission = Color(1.0, 0.55, 0.15)
		wm.emission_energy_multiplier = 1.4
		var ring := TOR(b, Vector3(0, 0.55, 0.7), 0.3, 0.345, wm, Vector3(90, 0, 0))
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.visible = false
		wave_nodes.append(ring)

func building_street(b: Node3D) -> void:
	# v8 GROUNDING (indal: «العماره وقفه علي الهواء»): the cutaway tower now
	# stands on a real street set — foundation plinth, sidewalk, curb, road
	# with lane dashes, streetlights, trees, neighbours, sky backdrop, and a
	# large soft contact shadow. Nothing floats; base meets pavement.
	var asphalt := std(Color(0.23, 0.24, 0.26), 0.96)
	var pavement := std(Color(0.55, 0.53, 0.5), 0.94)
	var pavement_d := std(Color(0.46, 0.44, 0.42), 0.94)
	# sky backdrop behind tower (gradient bands, hazy)
	B(b, Vector3(0, 3.4, -2.9), Vector3(11, 3.4, 0.05), emis(Color(0.34, 0.46, 0.64), 0.16))
	B(b, Vector3(0, 1.55, -2.88), Vector3(11, 1.1, 0.05), emis(Color(0.52, 0.6, 0.72), 0.15))
	B(b, Vector3(0, 0.55, -2.86), Vector3(11, 1.0, 0.05), emis(Color(0.7, 0.66, 0.58), 0.13))
	for ci in range(4):
		var cm := std(Color(0.9, 0.91, 0.93, 0.32), 1.0)
		cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var cl := S(b, Vector3(-2.4 + ci * 1.7, 3.9 - (ci % 2) * 0.55, -2.7), Vector3(1.5, 0.16, 0.06), cm)
		cl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# ground slab (city block) + foundation plinth the tower sits IN
	B(b, Vector3(0, -0.06, 0.9), Vector3(11, 0.12, 8.6), pavement_d, Vector3.ZERO, "CityGround")
	B(b, Vector3(0, 0.045, -0.05), Vector3(1.15, 0.09, 0.95), std(Color(0.5, 0.47, 0.43), 0.92), Vector3.ZERO, "FoundationPlinth")
	B(b, Vector3(0, 0.095, -0.05), Vector3(0.95, 0.02, 0.8), std(Color(0.58, 0.55, 0.5), 0.9))
	soft_shadow(b, Vector3(0, 0.012, 0.12), 0.85, 0.55, 0.5)
	soft_shadow(b, Vector3(0.25, 0.014, 0.35), 1.15, 0.7, 0.32)
	# sidewalk in front of entrance, slab joints, curb, road, lane dashes
	B(b, Vector3(0, 0.015, 0.85), Vector3(7.5, 0.03, 1.5), pavement, Vector3.ZERO, "Sidewalk")
	for i in range(9):
		B(b, Vector3(-3.2 + i * 0.8, 0.032, 0.85), Vector3(0.025, 0.006, 1.5), pavement_d)
	B(b, Vector3(0, 0.045, 1.66), Vector3(7.5, 0.09, 0.14), std(Color(0.62, 0.6, 0.57), 0.9), Vector3.ZERO, "Curb")
	B(b, Vector3(0, 0.005, 3.15), Vector3(7.5, 0.02, 2.9), asphalt, Vector3.ZERO, "Road")
	for i in range(7):
		B(b, Vector3(-3.0 + i * 1.0, 0.018, 3.15), Vector3(0.55, 0.006, 0.09), std(Color(0.85, 0.82, 0.7), 0.8))
	B(b, Vector3(0, 0.017, 1.95), Vector3(7.5, 0.005, 0.07), std(Color(0.8, 0.78, 0.72), 0.8))
	# manhole + drain grate on road/sidewalk edge
	C(b, Vector3(-1.3, 0.02, 2.6), 0.22, 0.012, std(Color(0.32, 0.33, 0.35), 0.7, 0.4), Vector3.ZERO, 28)
	for i in range(5):
		B(b, Vector3(1.7, 0.035, 1.5 + i * 0.07), Vector3(0.4, 0.008, 0.035), M["steel_d"])
	# neighbouring grounded blocks left/right (depth, lit windows)
	for nb in [[-1.85, -0.55, 1.15, 2.1], [1.95, -0.7, 1.3, 2.55], [-3.1, -1.1, 1.2, 3.0]]:
		var nx: float = nb[0]; var nz: float = nb[1]; var nw: float = nb[2]; var nh: float = nb[3]
		B(b, Vector3(nx, nh * 0.5, nz), Vector3(nw, nh, 0.7), std(Color(0.52, 0.5, 0.48), 0.95))
		B(b, Vector3(nx, nh + 0.03, nz), Vector3(nw + 0.08, 0.06, 0.78), std(Color(0.44, 0.42, 0.4), 0.95))
		B(b, Vector3(nx, 0.05, nz + 0.2), Vector3(nw + 0.15, 0.1, 0.9), pavement_d)
		soft_shadow(b, Vector3(nx, 0.012, nz + 0.55), nw * 0.62, 0.42, 0.4)
		for row in range(int(nh / 0.24)):
			for col in range(3):
				var lit := (row * 4 + col * 3 + int(nx * 10.0)) % 5 == 0
				B(b, Vector3(nx - nw * 0.3 + col * nw * 0.3, 0.3 + row * 0.24, nz + 0.356),
					Vector3(0.13, 0.15, 0.015), emis(Color(1.0, 0.76, 0.42), 0.8) if lit else std(Color(0.2, 0.27, 0.36), 0.55))
	# streetlights (pole + arm + warm lamp + pool of light on pavement)
	for sx in [-1.55, 1.55]:
		C(b, Vector3(sx, 0.85, 1.45), 0.035, 1.7, M["steel_d"], Vector3.ZERO, 14)
		C(b, Vector3(sx, 0.06, 1.45), 0.11, 0.12, M["steel_d"], Vector3.ZERO, 16)
		B(b, Vector3(sx, 1.72, 1.72), Vector3(0.05, 0.05, 0.6), M["steel_d"])
		S(b, Vector3(sx, 1.68, 1.98), Vector3(0.16, 0.1, 0.22), emis(Color(1.0, 0.82, 0.52), 1.5))
		omni(b, Vector3(sx, 1.6, 1.95), Color(1.0, 0.8, 0.52), 0.5, 2.6)
		soft_shadow(b, Vector3(sx, 0.034, 1.45), 0.16, 0.13, 0.35)
	# street trees in planters along sidewalk
	for tx in [-2.5, -0.95, 0.95, 2.5]:
		B(b, Vector3(tx, 0.09, 1.15), Vector3(0.42, 0.18, 0.42), M["terra"])
		C(b, Vector3(tx, 0.5, 1.15), 0.045, 0.7, std(Color(0.36, 0.28, 0.2), 0.95), Vector3.ZERO, 12)
		for j in range(5):
			var a := j * 1.26 + tx
			S(b, Vector3(tx + cos(a) * 0.2, 1.02 + 0.13 * sin(j * 1.9), 1.15 + sin(a) * 0.2),
				Vector3(0.44, 0.38, 0.44), M["leaf"] if j % 2 == 0 else M["leaf_l"])
		soft_shadow(b, Vector3(tx, 0.034, 1.18), 0.34, 0.28, 0.38)
	# parked car on road (muted, grounded on wheels + shadow)
	var car := node3d(b, Vector3(-2.15, 0, 2.45), "ParkedCar")
	var car_m := std(Color(0.36, 0.44, 0.52), 0.32, 0.55)
	B(car, Vector3(0, 0.34, 0), Vector3(1.65, 0.34, 0.72), car_m)
	B(car, Vector3(-0.08, 0.62, 0), Vector3(0.9, 0.3, 0.66), car_m)
	B(car, Vector3(-0.08, 0.64, 0), Vector3(0.82, 0.22, 0.68), M["glass_dark"])
	B(car, Vector3(0.84, 0.36, 0.2), Vector3(0.04, 0.1, 0.18), emis(Color(1.0, 0.88, 0.6), 0.9))
	B(car, Vector3(0.84, 0.36, -0.2), Vector3(0.04, 0.1, 0.18), emis(Color(1.0, 0.88, 0.6), 0.9))
	B(car, Vector3(-0.84, 0.38, 0.2), Vector3(0.04, 0.09, 0.18), emis(Color(0.85, 0.25, 0.2), 0.8))
	B(car, Vector3(-0.84, 0.38, -0.2), Vector3(0.04, 0.09, 0.18), emis(Color(0.85, 0.25, 0.2), 0.8))
	for wx in [-0.55, 0.55]:
		for wz in [-0.36, 0.36]:
			C(car, Vector3(wx, 0.17, wz), 0.17, 0.09, M["black"], Vector3(90, 0, 0), 24)
			C(car, Vector3(wx, 0.17, wz * 1.02), 0.085, 0.1, M["chrome"], Vector3(90, 0, 0), 18)
	soft_shadow(b, Vector3(-2.15, 0.02, 2.45), 0.95, 0.48, 0.45)
	# bollards + bench + bin near entrance
	for bx in [-0.75, 0.75]:
		C(b, Vector3(bx, 0.22, 1.35), 0.055, 0.44, M["steel_d"], Vector3.ZERO, 16)
		S(b, Vector3(bx, 0.46, 1.35), Vector3(0.11, 0.08, 0.11), M["chrome"])
	B(b, Vector3(1.15, 0.3, 0.55), Vector3(0.85, 0.06, 0.34), M["oak"])
	B(b, Vector3(1.15, 0.52, 0.4), Vector3(0.85, 0.3, 0.05), M["oak"])
	for lx in [0.82, 1.48]:
		B(b, Vector3(lx, 0.14, 0.55), Vector3(0.06, 0.28, 0.3), M["black"])
	soft_shadow(b, Vector3(1.15, 0.034, 0.55), 0.5, 0.26, 0.35)
	C(b, Vector3(-1.15, 0.3, 0.55), 0.17, 0.6, M["sage"], Vector3.ZERO, 22, 0.15)
	soft_shadow(b, Vector3(-1.15, 0.034, 0.55), 0.24, 0.2, 0.35)


func pendants() -> void:
	for x in [-1.0, 0.55]:
		var p := node3d(self, Vector3(x, 0, -0.85), "Pendant")
		C(p, Vector3(0, 3.45, 0), 0.012, 0.75, M["black"])
		C(p, Vector3(0, 3.82, 0), 0.06, 0.05, M["brass"], Vector3.ZERO, 24)
		C(p, Vector3(0, 3.02, 0), 0.27, 0.3, M["sage"], Vector3.ZERO, 36, 0.085)
		TOR(p, Vector3(0, 2.88, 0), 0.24, 0.275, M["brass"])
		S(p, Vector3(0, 2.9, 0), Vector3(0.11, 0.11, 0.11), emis(Color(1.0, 0.86, 0.62), 1.25))
		omni(p, Vector3(0, 2.78, 0), Color(1.0, 0.87, 0.68), 0.45, 4.6)

func foreground() -> void:
	var t3 := node3d(self, Vector3(1.95, 0, 1.55), "Table")
	C(t3, Vector3(0, 0.76, 0), 0.72, 0.055, M["oak_light"], Vector3.ZERO, 40)
	TOR(t3, Vector3(0, 0.735, 0), 0.68, 0.725, M["oak_dark"])
	soft_shadow(self, Vector3(1.95, 0.006, 1.55), 0.62, 0.52, 0.3)
	C(t3, Vector3(0, 0.38, 0), 0.055, 0.76, M["black"])
	C(t3, Vector3(0, 0.03, 0), 0.34, 0.05, M["black"], Vector3.ZERO, 32)
	C(t3, Vector3(-0.3, 0.83, -0.15), 0.05, 0.1, std(Color(0.4, 0.58, 0.64), 0.4), Vector3.ZERO, 28, 0.058)
	C(t3, Vector3(0.12, 0.8, 0.1), 0.13, 0.025, M["white"], Vector3.ZERO, 32, 0.16)
	S(t3, Vector3(0.12, 0.84, 0.1), Vector3(0.16, 0.07, 0.16), std(Color(0.85, 0.6, 0.34), 0.85))
	C(t3, Vector3(0.38, 0.9, -0.3), 0.07, 0.2, M["glass"], Vector3.ZERO, 24, 0.045)
	for i in range(5):
		var a := i * 1.26
		S(t3, Vector3(0.38 + cos(a) * 0.07, 1.08 + 0.04 * sin(i * 2.0), -0.3 + sin(a) * 0.07),
			Vector3(0.09, 0.09, 0.09), std([Color(0.88, 0.45, 0.4), Color(0.95, 0.75, 0.4), Color(0.9, 0.6, 0.7)][i % 3], 0.7))
	for sx in [1.15, 2.5]:
		C(self, Vector3(sx, 0.52, 1.95), 0.23, 0.06, M["sage_fabric"], Vector3.ZERO, 32)
		soft_shadow(self, Vector3(sx, 0.006, 1.95), 0.3, 0.26, 0.28)
		C(self, Vector3(sx, 0.26, 1.95), 0.04, 0.52, M["black"])
		TOR(self, Vector3(sx, 0.18, 1.95), 0.14, 0.17, M["chrome"])

func man() -> void:
	# Creatorize home-cook variant (changed outfit/features), animated Sprite3D frames.
	# char_tilt pivots at the feet so lean/pitch acting never slides or lifts the feet.
	char_root = Node3D.new(); char_root.name = "ManRoot"; add_child(char_root)
	char_tilt = Node3D.new(); char_tilt.name = "ManTilt"; char_root.add_child(char_tilt)
	char_sprite = Sprite3D.new(); char_sprite.name = "Man"
	char_sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED  # manual yaw in timeline():
	# billboard mode ignores node rotation, which would kill the lean/pitch acting
	char_sprite.shaded = false
	char_sprite.modulate = Color(0.9, 0.88, 0.86)  # v6: face not brighter than room
	char_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	char_sprite.alpha_scissor_threshold = 0.5
	char_sprite.double_sided = true
	char_sprite.pixel_size = 0.002822
	char_sprite.position = Vector3(0, 0.993, 0)  # feet exactly on floor (bbox 736/768)
	char_tilt.add_child(char_sprite)
	char_shadow_root = soft_shadow(char_root, Vector3(0, 0.006, 0.04), 0.34, 0.25, 0.34)
	set_char("idle", 0)
	char_root.position = Vector3(-1.55, 0, -0.55)

func set_char(anim: String, frame: int) -> void:
	var counts := {"idle":24,"walk":18,"carry_bowl":18,"press_button":18,"stir":24,"shocked_cold_bite":24}
	var f := frame % int(counts[anim])
	var key := anim + "/" + str(f)
	if not char_cache.has(key):
		char_cache[key] = load("res://assets/char/%s/%s_%02d.png" % [anim, anim, f])
	char_sprite.texture = char_cache[key]

func seg(tt: float, a: float, b: float) -> float:
	var x := clampf((tt - a) / (b - a), 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

func timeline(tt: float) -> void:
	# FINAL 44s word-sync timeline (indal voice 44.19s, plate 1320f/30fps).
	# Kitchen hook -> shocked cold core -> building30 analogy -> loop press.
	# Walk planted: distance 2.447m, root 1.575m/s = stride 0.945/0.6s, 1.554s.
	var start := Vector3(-1.55, 0, -0.55)
	var press_spot := Vector3(0.66, 0, -1.60)
	var pos := press_spot
	if tt < 0.9:
		pos = start; set_char("idle", int(tt * 30.0))
	elif tt < 2.454:
		pos = start.lerp(press_spot, clampf((tt - 0.9) / 1.554, 0.0, 1.0))
		set_char("walk", int((tt - 0.9) * 30.0))
	elif tt < 3.9:
		set_char("carry_bowl", int((tt - 2.454) * 30.0))
	elif tt < 4.5:
		set_char("press_button", int((tt - 3.9) * 30.0))
	elif tt < 8.6:
		# v8 acting: impatient pacing, planted feet. Slow walk cycle 18f/15fps
		# = 1.2s, root speed = stride 0.945/1.2 = 0.7875 m/s exactly.
		var pace := press_spot + Vector3(-0.709, 0, 0.12)
		if tt < 5.0:
			set_char("idle", int((tt - 4.5) * 30.0))
		elif tt < 5.9:
			pos = press_spot.lerp(pace, clampf((tt - 5.0) / 0.9, 0.0, 1.0))
			set_char("walk", int((tt - 5.0) * 15.0))
		elif tt < 6.7:
			pos = pace; set_char("idle", int((tt - 5.9) * 30.0))
		elif tt < 7.6:
			pos = pace.lerp(press_spot, clampf((tt - 6.7) / 0.9, 0.0, 1.0))
			set_char("walk", int((tt - 6.7) * 15.0))
		else:
			set_char("press_button", int((tt - 7.6) * 30.0))
	elif tt < 13.3:
		if tt < 9.4:
			set_char("carry_bowl", int((tt - 8.6) * 30.0))
		elif tt < 12.4:
			set_char("shocked_cold_bite", int((tt - 9.4) * 30.0))
		else:
			set_char("idle", int((tt - 12.4) * 30.0))
	elif tt < 19.4:
		if tt < 15.5:
			set_char("stir", int((tt - 13.3) * 30.0))
		elif tt < 16.3:
			set_char("shocked_cold_bite", int((tt - 15.5) * 30.0))
		elif tt < 18.2:
			set_char("stir", int((tt - 16.3) * 30.0))
		else:
			set_char("carry_bowl", int((tt - 18.2) * 30.0))
	elif tt < 38.2:
		set_char("idle", int((tt - 19.4) * 30.0))
	elif tt < 39.754:
		pos = press_spot.lerp(start, clampf((tt - 38.2) / 1.554, 0.0, 1.0))
		set_char("walk", int((tt - 38.2) * 30.0))
	elif tt < 40.6:
		pos = start; set_char("idle", int((tt - 39.754) * 30.0))
	elif tt < 42.154:
		pos = start.lerp(press_spot, clampf((tt - 40.6) / 1.554, 0.0, 1.0))
		set_char("walk", int((tt - 40.6) * 30.0))
	elif tt < 42.6:
		set_char("carry_bowl", int((tt - 42.154) * 30.0))
	elif tt < 43.6:
		set_char("press_button", int((tt - 42.6) * 30.0))
	else:
		set_char("idle", int((tt - 43.6) * 30.0))
	char_root.position = pos
	var lean := 0.0; var pitch := 0.0; var bob := 0.0
	if tt < 0.9:
		lean = 1.4 * sin(tt * 2.4)
	elif tt < 2.454:
		lean = -1.6
	elif tt < 3.9:
		lean = -2.2 + 0.8 * sin((tt - 2.454) * 3.0); pitch = -2.0
	elif tt < 4.5:
		lean = lerpf(-2.2, -4.6, seg(tt, 3.9, 4.15)); pitch = -3.2
	elif tt < 8.6:
		var wt := tt - 4.5
		lean = lerpf(-4.6, -2.2, seg(tt, 4.5, 5.0)) + 2.0 * sin(wt * 2.6)
		pitch = -2.6 + 0.7 * sin(wt * 1.3)
		var tap := (seg(tt, 5.4, 5.7) * (1.0 - seg(tt, 6.4, 6.7))
			+ seg(tt, 7.6, 7.9) * (1.0 - seg(tt, 8.4, 8.6)))
		bob = 0.011 * tap * absf(sin(wt * 11.0))
		lean += 0.7 * tap * sin(wt * 11.0)
	elif tt < 13.3:
		bob = 0.05 * sin(clampf((tt - 11.6) / 0.4, 0.0, 1.0) * PI)
		lean = 5.2 * seg(tt, 11.6, 11.95) - 2.4 * seg(tt, 12.4, 13.0) + 1.4 * sin(tt * 5.0); pitch = 3.0
	elif tt < 19.4:
		lean = -1.8 + 1.0 * sin(tt * 1.7); pitch = -1.6
	elif tt < 38.2:
		lean = 1.0 * sin(tt * 1.8)
	elif tt < 42.6:
		lean = -1.6 + 0.6 * sin(tt * 2.0)
	elif tt < 43.6:
		lean = lerpf(-2.2, -4.6, seg(tt, 42.6, 42.9)); pitch = -3.2
	else:
		lean = -2.0 + 0.8 * sin(tt * 2.0); pitch = -2.0
	# v8 squash-and-stretch + breathing (feet stay planted: y follows scale)
	var squash := 1.0 + 0.012 * sin(tt * 2.1)
	if tt > 11.55 and tt < 12.3:
		squash = 1.0 + 0.07 * sin(clampf((tt - 11.55) / 0.75, 0.0, 1.0) * PI)
	elif (tt > 4.05 and tt < 4.55) or (tt > 42.8 and tt < 43.3):
		squash = 0.965
	char_sprite.scale = Vector3(2.0 - squash, squash, 1.0)
	char_tilt.rotation_degrees = Vector3(pitch, 0, lean)
	char_sprite.position.y = 0.993 * squash + bob
	var sh := 1.0 - bob * 1.6
	char_shadow_root.scale = Vector3(sh, 1.0, sh)
	set_fridge_door(clampf(0.12 + 0.8 * seg(tt, 0.05, 0.55) - 0.75 * seg(tt, 1.3, 2.0)
		+ 0.8 * seg(tt, 39.8, 40.3) - 0.8 * seg(tt, 41.2, 41.8), 0.0, 1.0))
	var door := (seg(tt, 2.6, 3.1) - seg(tt, 3.4, 3.8) + seg(tt, 8.6, 9.0)
		- seg(tt, 12.8, 13.3) + seg(tt, 42.2, 42.5) - seg(tt, 42.5, 42.8))
	set_microwave_door(clampf(door, 0.0, 1.0))
	if tt > 4.2 and tt < 8.6:
		set_turntable((tt - 4.2) * 180.0)
	elif tt >= 13.3 and tt < 19.4:
		set_turntable(792.0 + (tt - 13.3) * 90.0)
	elif tt >= 43.0:
		set_turntable(1341.0 + (tt - 43.0) * 180.0)
	if mw_dial: mw_dial.rotation_degrees.z = -70.0 * seg(tt, 4.2, 4.5)
	if mw_cavity_light:
		var cav := 0.22 + 0.36 * seg(tt, 4.2, 4.5) * (1.0 - seg(tt, 8.55, 8.85))
		cav += 0.3 * seg(tt, 13.3, 13.8) * (1.0 - seg(tt, 18.9, 19.4))
		cav += 0.36 * seg(tt, 43.0, 43.3)
		mw_cavity_light.light_energy = cav
	if mw_panel_light:
		mw_panel_light.light_energy = 0.32 + 0.22 * exp(-pow((tt - 4.15) * 6.0, 2.0)) + 0.22 * exp(-pow((tt - 42.85) * 6.0, 2.0))
	for i in range(steam_nodes.size()):
		var sn: MeshInstance3D = steam_nodes[i]
		var grow := 0.6 + 0.9 * seg(tt, 5.4, 9.6) - 0.7 * seg(tt, 12.0, 14.0) + 0.8 * seg(tt, 43.4, 44.2)
		sn.scale = Vector3.ONE * maxf(grow, 0.25)
	# wave rings vs building: absorbed low floors, bounce after 28s
	for i in range(wave_nodes.size()):
		var ring: MeshInstance3D = wave_nodes[i]
		ring.visible = tt > 20.5 and tt < 37.5
		if ring.visible:
			var ph := fmod(tt - 20.5 + float(i) * 0.73, 2.2) / 2.2
			var zz := lerpf(0.78, 0.16, ph)
			if tt > 28.0:
				zz = 0.16 + 0.62 * absf(ph * 2.0 - 1.0)
			ring.position = Vector3(0, 0.45 + 0.14 * float(i), zz)
			var rs := 0.35 + 0.45 * ph
			ring.scale = Vector3(rs, rs, rs)
	if resident:
		resident.position.x = 0.014 * sin(tt * 26.0) * seg(tt, 24.0, 25.0)
		resident.position.y = 2.0 + 0.008 * absf(sin(tt * 13.0)) * seg(tt, 24.0, 25.0)
		resident.rotation_degrees.z = 4.5 * sin(tt * 4.2) * seg(tt, 24.0, 25.0)
	var keys := [
		[0.0, Vector3(-0.75, 1.86, 5.55), Vector3(-0.75, 1.15, -1.90), 52.0],
		[1.6, Vector3(-1.35, 1.62, 2.85), Vector3(-0.25, 1.08, -1.20), 48.0],
		[3.1, Vector3(0.92, 1.64, 0.62), Vector3(0.52, 1.12, -2.05), 46.0],
		[4.6, Vector3(1.38, 1.60, 0.42), Vector3(0.78, 1.10, -2.05), 44.0],
		[6.2, Vector3(1.92, 1.82, 1.72), Vector3(0.18, 1.22, -2.30), 50.0],
		[7.7, Vector3(1.95, 1.62, 0.28), Vector3(0.58, 1.12, -1.70), 46.0],
		[9.2, Vector3(1.72, 1.56, 0.05), Vector3(0.60, 1.14, -1.65), 44.0],
		[11.0, Vector3(1.45, 1.50, 0.90), Vector3(0.62, 1.15, -1.80), 42.0],
		[13.3, Vector3(1.90, 1.55, 0.60), Vector3(0.60, 1.20, -2.00), 42.0],
		[16.0, Vector3(1.20, 1.75, 2.00), Vector3(0.60, 1.20, -2.10), 46.0],
		[19.4, Vector3(3.00, 1.80, 3.20), Vector3(4.00, 1.50, -1.60), 50.0],
		[21.5, Vector3(4.35, 0.95, 4.60), Vector3(4.60, 1.25, -1.62), 50.0],
		[24.5, Vector3(3.55, 1.05, 2.90), Vector3(4.60, 1.05, -1.62), 46.0],
		[27.0, Vector3(5.20, 2.20, 2.40), Vector3(4.60, 2.00, -1.62), 44.0],
		[30.0, Vector3(4.00, 1.90, 3.00), Vector3(4.60, 1.60, -1.62), 48.0],
		[33.5, Vector3(5.45, 1.35, 4.40), Vector3(4.60, 1.45, -1.62), 50.0],
		[36.5, Vector3(3.20, 1.85, 3.40), Vector3(3.00, 1.40, -1.80), 50.0],
		[39.0, Vector3(1.60, 1.70, 2.00), Vector3(0.20, 1.15, -1.60), 48.0],
		[41.3, Vector3(-0.90, 1.65, 2.20), Vector3(-1.20, 1.15, -1.20), 46.0],
		[43.0, Vector3(1.30, 1.60, 1.00), Vector3(0.66, 1.12, -1.90), 44.0],
		[44.2, Vector3(1.80, 1.75, 2.20), Vector3(0.30, 1.15, -1.90), 48.0],
	]
	var done := false
	for i in range(keys.size() - 1):
		if tt >= keys[i][0] and tt <= keys[i + 1][0]:
			var u0 := clampf((tt - keys[i][0]) / (keys[i + 1][0] - keys[i][0]), 0.0, 1.0)
			var u := 0.5 * u0 + 0.5 * u0 * u0 * (3.0 - 2.0 * u0)
			var p0: Vector3 = keys[i][1]; var p1: Vector3 = keys[i + 1][1]
			var l0: Vector3 = keys[i][2]; var l1: Vector3 = keys[i + 1][2]
			cam_node.position = p0.lerp(p1, u)
			cam_node.fov = lerpf(keys[i][3], keys[i + 1][3], u)
			cam_node.look_at(l0.lerp(l1, u), Vector3.UP)
			done = true
			break
	char_sprite.rotation.y = atan2(cam_node.position.x - pos.x, cam_node.position.z - pos.z)
	if not done and tt > 44.2:
		var lp: Vector3 = keys[keys.size() - 1][1]
		var ll: Vector3 = keys[keys.size() - 1][2]
		cam_node.position = lp; cam_node.look_at(ll, Vector3.UP)

func camera() -> void:
	var cam := Camera3D.new(); cam.name = "Camera"; cam_node = cam
	match cam_mode:
		"microwave":
			cam.position = Vector3(1.25, 1.5, -0.35); cam.fov = 46
			add_child(cam); cam.look_at(Vector3(0.6, 1.3, -2.3), Vector3.UP)
		"building":
			cam.position = Vector3(1.35, 1.7, 1.6); cam.fov = 50
			add_child(cam); cam.look_at(Vector3(1.52, 1.55, -1.62), Vector3.UP)
		_:
			cam.position = Vector3(-0.75, 1.86, 5.55); cam.fov = 52
			add_child(cam); cam.look_at(Vector3(-0.75, 1.22, -1.9), Vector3.UP)
	cam.current = true

func _process(delta: float) -> void:
	t += delta
	if chunk_mode:
		# GitHub chunk render: absolute frame -> looped 10s timeline (300f)
		timeline(float(from_frame + frames) / 30.0)
		frames += 1
		if to_frame > from_frame and from_frame + frames >= to_frame:
			get_tree().quit()
		return
	if movie_mode:
		timeline(minf(t, 44.2))
		return
	frames += 1
	if hero_time >= 0.0:
		timeline(hero_time)
	if frames == 10:
		var img := get_viewport().get_texture().get_image()
		if out_path.ends_with(".jpg") or out_path.ends_with(".jpeg"):
			img.save_jpg(out_path, 0.92)
		else:
			img.save_png(out_path)
		print("SHOT SAVED ", out_path, " ", img.get_size())
		get_tree().quit()
