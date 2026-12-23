class_name Effects
extends RefCounted
## Short particle bursts.


## One-shot burst of small glowing dots at `pos`. Frees itself when done.
static func burst(parent: Node, pos: Vector3, color: Color, amount := 16, speed := 3.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.05
	mesh.height = 0.1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	p.mesh = mesh
	p.one_shot = true
	p.amount = amount
	p.lifetime = 0.5
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -6.0, 0)
	p.finished.connect(p.queue_free)
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	return p


## A glowing tail behind a flying ball or shell. The dots stay where they were left, so they form a trail.
static func trail(body: Node3D, color: Color, size := 0.2, amount := 12) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.disable_receive_shadows = true
	mesh.material = mat
	p.mesh = mesh
	p.name = "Trail"
	p.amount = amount
	p.lifetime = 0.4
	p.local_coords = false
	p.direction = Vector3.ZERO
	p.spread = 180.0
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.3
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 1.0
	p.scale_amount_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, color)
	grad.set_color(1, Color(color.r, color.g * 0.4, color.b * 0.2, 0.0))
	p.color_ramp = grad
	body.add_child(p)
	p.emitting = true
	return p


const EXPLOSION_TIME := 1.6


static func _particles(mesh: Mesh, amount: int, life: float, speed: Vector2, spread: float, gravity: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.one_shot = true
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = spread
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	p.gravity = gravity
	p.emitting = true
	return p


## A soft round blob (white in the middle, clear at the edge) so that particle quads do not look square.
static func _blob() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	return tex


static func _glow(color: Color, additive := true, soft := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	if soft:
		mat.albedo_texture = _blob()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return mat


## A big blast at `pos`: a flash of light, a shockwave ring, fire, sparks, smoke and flying debris.
## `size` 1.0 is a cannonball hit; a mortar shell uses 1.5. Everything frees itself. Returns the holder node.
static func explosion(parent: Node, pos: Vector3, color := Color(1.0, 0.55, 0.15), size := 1.0) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Explosion"
	parent.add_child(holder)
	holder.global_position = pos

	# Light flash.
	var light := OmniLight3D.new()
	light.light_color = color.lerp(Color(1, 0.9, 0.7), 0.4)
	light.light_energy = 6.0 * size
	light.omni_range = 5.0 * size
	holder.add_child(light)

	# Shockwave ring on the ground plane.
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.42
	torus.outer_radius = 0.5
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(color.r, color.g, color.b, 0.8)
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	torus.material = ring_mat
	ring.mesh = torus
	ring.scale = Vector3.ONE * 0.2
	holder.add_child(ring)

	# Fire: big soft quads that grow and fade from yellow to red.
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.9) * size
	quad.material = _glow(Color(1, 1, 1), true, true)
	var fire := _particles(quad, int(18 * size), 0.7, Vector2(1.0, 3.0) * size, 180.0, Vector3(0, 1.5, 0))
	var fire_grad := Gradient.new()
	fire_grad.set_color(0, Color(1.0, 0.95, 0.6, 0.9))
	fire_grad.set_color(1, Color(color.r, color.g * 0.3, 0.0, 0.0))
	fire.color_ramp = fire_grad
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(0.4, 1.0))
	grow.add_point(Vector2(1, 0.7))
	fire.scale_amount_curve = grow
	holder.add_child(fire)

	# Sparks: thin bright streaks thrown far.
	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.035
	spark_mesh.height = 0.14
	spark_mesh.material = _glow(Color(1, 0.85, 0.4), true)
	var sparks := _particles(spark_mesh, int(36 * size), 0.9, Vector2(4.0, 9.0) * size, 180.0, Vector3(0, -7.0, 0))
	holder.add_child(sparks)

	# Smoke: dark puffs that rise slowly and stay a while.
	var smoke_quad := QuadMesh.new()
	smoke_quad.size = Vector2(1.1, 1.1) * size
	smoke_quad.material = _glow(Color(1, 1, 1), false, true)
	var smoke := _particles(smoke_quad, int(10 * size), EXPLOSION_TIME, Vector2(0.4, 1.4) * size, 60.0, Vector3(0, 0.8, 0))
	var smoke_grad := Gradient.new()
	smoke_grad.set_color(0, Color(0.25, 0.22, 0.2, 0.7))
	smoke_grad.set_color(1, Color(0.1, 0.1, 0.1, 0.0))
	smoke.color_ramp = smoke_grad
	var puff := Curve.new()
	puff.add_point(Vector2(0, 0.3))
	puff.add_point(Vector2(1, 1.3))
	smoke.scale_amount_curve = puff
	holder.add_child(smoke)

	# Debris: small dark brass chunks that tumble and fall.
	var chunk := BoxMesh.new()
	chunk.size = Vector3(0.08, 0.05, 0.1)
	var chunk_mat := StandardMaterial3D.new()
	chunk_mat.albedo_color = Color(0.7, 0.45, 0.15)
	chunk_mat.metallic = 0.9
	chunk_mat.roughness = 0.4
	chunk.material = chunk_mat
	var debris := _particles(chunk, int(14 * size), 1.1, Vector2(3.0, 7.0) * size, 70.0, Vector3(0, -12.0, 0))
	debris.angular_velocity_min = -540.0
	debris.angular_velocity_max = 540.0
	holder.add_child(debris)

	var tween := holder.create_tween().set_parallel(true)
	tween.tween_property(light, "light_energy", 0.0, 0.35)
	tween.tween_property(ring, "scale", Vector3(3.2, 1.0, 3.2) * size * 1.0, 0.45).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring_mat, "albedo_color:a", 0.0, 0.45)
	tween.chain().tween_interval(EXPLOSION_TIME)
	tween.chain().tween_callback(holder.queue_free)
	return holder
