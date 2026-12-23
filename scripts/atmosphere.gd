class_name Atmosphere
extends RefCounted
## The look of the sky and the light: a warm steampunk dusk with haze, glow and shadows.


## Sets up `env` (sky, fog, glow, tonemap, ambient occlusion) and the warm, shadow-casting `sun`.
static func apply(env: Environment, sun: DirectionalLight3D) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.16, 0.18, 0.3)
	sky_mat.sky_horizon_color = Color(0.95, 0.55, 0.28)
	sky_mat.ground_horizon_color = Color(0.55, 0.32, 0.2)
	sky_mat.ground_bottom_color = Color(0.12, 0.09, 0.08)
	sky_mat.sky_curve = 0.22
	sky_mat.sun_angle_max = 25.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_bloom = 0.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.6, 0.38, 0.27)
	env.fog_density = 0.004
	env.fog_sky_affect = 0.4
	env.ssao_enabled = true
	env.ssao_radius = 1.0
	env.ssao_intensity = 2.0
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_color = Color(1.0, 0.8, 0.55)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
