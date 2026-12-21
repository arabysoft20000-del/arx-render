extends Node3D
# Forward+ capability/speed test: SDFGI+SSR+SSAO/SSIL+volumetric fog+DOF, 30 frames.
var cam: Camera3D
var t := 0.0

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.10, 0.18, 0.38)
	sm.sky_horizon_color = Color(0.85, 0.55, 0.30)
	sm.ground_bottom_color = Color(0.05, 0.04, 0.03)
	sm.ground_horizon_color = Color(0.45, 0.30, 0.20)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.sdfgi_enabled = true
	env.sdfgi_use_occlusion = true
	env.ssr_enabled = true
	env.ssao_enabled = true
	env.ssil_enabled = true
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.02
	env.volumetric_fog_albedo = Color(0.7, 0.75, 0.85)
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	sun.light_energy = 2.2
	sun.light_color = Color(1.0, 0.82, 0.62)
	sun.shadow_enabled = true
	sun.light_volumetric_fog_energy = 1.5
	add_child(sun)

	var spot := SpotLight3D.new()
	spot.position = Vector3(-3, 4, 2)
	spot.rotation_degrees = Vector3(-50, 35, 0)
	spot.light_energy = 8.0
	spot.light_color = Color(1.0, 0.75, 0.45)
	spot.spot_range = 18.0
	spot.shadow_enabled = true
	spot.light_volumetric_fog_energy = 3.0
	add_child(spot)

	# PBR ground (procedural noise roughness variation)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.08
	var nt := NoiseTexture2D.new()
	nt.width = 512
	nt.height = 512
	nt.noise = noise
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.32, 0.26, 0.20)
	ground_mat.roughness = 0.55
	ground_mat.roughness_texture = nt
	ground_mat.metallic = 0.05
	_add_box(Vector3(0, -0.25, 0), Vector3(30, 0.5, 30), ground_mat)

	# Back wall for GI bounce
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.75, 0.68, 0.58)
	wall_mat.roughness = 0.9
	_add_box(Vector3(0, 3, -6), Vector3(16, 6, 0.5), wall_mat)
	_add_box(Vector3(-6, 3, 0), Vector3(0.5, 6, 14), wall_mat)

	# Props: metallic sphere (SSR), colored boxes (GI), emissive lamp (glow/fog)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.9, 0.9, 0.92)
	metal.metallic = 1.0
	metal.roughness = 0.12
	var sph := MeshInstance3D.new()
	var smesh := SphereMesh.new()
	smesh.radius = 0.9
	smesh.height = 1.8
	sph.mesh = smesh
	sph.material_override = metal
	sph.position = Vector3(1.2, 0.9, -1.5)
	add_child(sph)

	for i in 4:
		var m := StandardMaterial3D.new()
		m.albedo_color = [Color(0.7, 0.2, 0.15), Color(0.15, 0.35, 0.7), Color(0.2, 0.6, 0.25), Color(0.85, 0.65, 0.2)][i]
		m.roughness = 0.7
		_add_box(Vector3(-2.4 + i * 1.3, 0.5 + (i % 2) * 0.5, -3.2), Vector3(1.1, 1.0 + (i % 2), 1.1), m)

	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1, 0.8, 0.5)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.72, 0.38)
	lamp_mat.emission_energy_multiplier = 4.0
	var lamp := MeshInstance3D.new()
	var ls := SphereMesh.new()
	ls.radius = 0.28
	ls.height = 0.56
	lamp.mesh = ls
	lamp.material_override = lamp_mat
	lamp.position = Vector3(-3, 2.6, -0.5)
	add_child(lamp)
	var omni := OmniLight3D.new()
	omni.position = lamp.position
	omni.light_energy = 3.0
	omni.light_color = Color(1.0, 0.72, 0.38)
	omni.omni_range = 9.0
	omni.shadow_enabled = true
	omni.light_volumetric_fog_energy = 2.0
	add_child(omni)

	cam = Camera3D.new()
	cam.position = Vector3(0, 2.0, 7.5)
	cam.fov = 50.0
	# CameraAttributesPhysical (4.5): DOF derives from aperture + focus distance;
	# dof_blur_* properties belong to CameraAttributesPractical, not Physical.
	var attr := CameraAttributesPhysical.new()
	attr.frustum_focal_length = 35.0
	attr.frustum_focus_distance = 9.5
	attr.exposure_aperture = 1.4
	attr.exposure_shutter_speed = 100.0
	cam.attributes = attr
	add_child(cam)
	cam.look_at_from_position(cam.position, Vector3(0, 1.2, -2))

func _add_box(pos: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)

func _process(delta: float) -> void:
	t += delta
	if cam and cam.is_inside_tree():
		cam.look_at_from_position(Vector3(sin(t * 0.4) * 0.8, 2.0 - t * 0.15, 7.5 - t * 1.2), Vector3(0, 1.2, -2))
