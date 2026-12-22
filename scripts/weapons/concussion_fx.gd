extends RefCounted

const Mark := preload("res://scripts/weapons/blast_mark.gd")
const BURST := preload("res://shaders/ion_burst.gdshader")
const WAVE := preload("res://shaders/shockwave_ring.gdshader")


# Only transforms and materials animate. Keep mesh buffers across shots.
static var _bolt_mesh := _unit_sphere(16, 8)
static var _cloud_mesh := _unit_sphere(40, 22)


static func _unit_sphere(segments: int, rings: int) -> SphereMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = segments
	sphere.rings = rings
	return sphere


static func _mesh(parent: Node, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.top_level = true
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.global_position = at
	return node


static func _glow(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_color = color
	return mat


static func fire(parent: Node, origin: Vector3, end: Vector3, focused: bool, normal: Vector3, radius: float) -> void:
	var distance := origin.distance_to(end)
	var axis := origin.direction_to(end)
	var travel := clampf(distance / 400.0, 0.025, 0.095)
	if focused:
		if distance > 0.01:
			_waves(parent, origin, axis, distance)
		return
	if distance > 0.01:
		# A short, tapered pulse with a white core and a wider electric blue halo.
		var span := minf(2.6, distance * 0.55)
		for halo in [false, true]:
			var width := 0.17 if halo else 0.065
			var mat := _glow(Color(0.03,0.28,1,0.55) if halo else Color(0.48,0.95,1))
			var bolt := _mesh(parent, _bolt_mesh, origin + axis * span * 0.5, mat)
			bolt.quaternion = Quaternion(Vector3.UP, axis)
			bolt.scale = Vector3(width, span * (0.5 if halo else 0.4), width)
			var flight := bolt.create_tween()
			flight.tween_property(bolt, "global_position", end - axis * span * 0.5, travel)
			flight.tween_callback(bolt.queue_free)
	if not normal.is_zero_approx():
		var arrival := parent.create_tween()
		arrival.tween_interval(travel)
		arrival.tween_callback(_blast.bind(parent, end + normal * 0.09, normal, radius))


static func _waves(parent: Node, origin: Vector3, axis: Vector3, distance: float) -> void:
	# Staggered compression fronts widen and thin as they leave the muzzle.
	var reach := minf(distance, 44.0)
	var duration := clampf(reach / 105.0, 0.14, 0.42)
	var hoop := TorusMesh.new()
	hoop.inner_radius = 0.94
	hoop.outer_radius = 1.0
	hoop.rings = 48
	hoop.ring_segments = 6
	var aura := QuadMesh.new()
	aura.size = Vector2.ONE * 2.6
	var halo := ShaderMaterial.new()
	halo.shader = preload("res://shaders/pressure_wave.gdshader")
	for i in 6:
		var mat := _glow(Color(0.15,0.62,1.0,0.0))
		var ring := _mesh(parent, hoop, origin, mat)
		ring.name = "PressureWave%d" % i
		ring.quaternion = Quaternion(Vector3.UP, axis)
		ring.scale = Vector3.ONE * 0.085
		var echo := MeshInstance3D.new()
		echo.mesh = aura
		echo.material_override = halo.duplicate()
		echo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		echo.rotation.x = PI / 2
		ring.add_child(echo)
		ring.visible = false
		var motion := ring.create_tween()
		motion.tween_interval(i * 0.038)
		motion.tween_callback(ring.show)
		motion.tween_property(ring, "global_position", origin + axis * reach, duration)
		motion.parallel().tween_property(ring, "scale", Vector3.ONE * minf(1.8, 0.24 + reach * 0.085), duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		motion.parallel().tween_property(mat, "albedo_color:a", 0.86, duration * 0.12)
		motion.parallel().tween_property(mat, "albedo_color:a", 0.0, duration * 0.88).set_delay(duration * 0.12)
		motion.parallel().tween_method(func(value: float): echo.material_override.set_shader_parameter("opacity", value), 1.0, 0.0, duration * 0.45).set_delay(duration * 0.55)
		motion.tween_callback(ring.queue_free)


static func _blast(parent: Node, point: Vector3, normal: Vector3, radius: float) -> void:
	# Cover a larger visual area without changing the server damage radius.
	var extent := radius * 1.2
	_cloud(parent, point, normal, radius)
	var center := point - normal * 0.09
	var patch: ArrayMesh
	for body in parent.get_tree().get_nodes_in_group("oasis_terrain"):
		if body.get_world_3d() == parent.get_viewport().find_world_3d():
			patch = Mark.terrain(body.get_meta("oasis_faces"), center, extent)
			if patch != null:
				break
	for surface in [false, true]:
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * extent * (2.1 if surface else 1.45)
		var mat := ShaderMaterial.new()
		mat.shader = WAVE if surface else BURST
		mat.set_shader_parameter("seed", randf() * 50)
		if surface:
			mat.set_shader_parameter("ion", true)
			mat.set_shader_parameter("wave_color", Vector3(0.015,0.24,1.0))
		var wrap := patch != null
		if wrap:
			mat.set_shader_parameter("terrain_radius", extent if surface else extent * 0.725)
		var disc := _mesh(parent, patch if wrap else quad, center if wrap else point, mat)
		disc.name = "ShockFront" if surface else "IonBurst"
		if surface and not wrap:
			disc.quaternion = Quaternion(Vector3.BACK, normal)
		var fade := disc.create_tween()
		fade.tween_method(func(t: float): mat.set_shader_parameter("progress", t), 0.0, 1.0, 0.48 if surface else 0.59)
		fade.tween_callback(disc.queue_free)

	var light := OmniLight3D.new()
	light.top_level = true
	light.light_color = Color(0.09, 0.45, 1)
	light.omni_range = extent * 1.6
	light.light_energy = 6.0
	parent.add_child(light)
	light.global_position = point + normal * 0.55
	var flash := light.create_tween()
	flash.tween_property(light, "light_energy", 0.0, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	flash.tween_callback(light.queue_free)

	var sparks := CPUParticles3D.new()
	sparks.top_level = true
	sparks.emitting = false
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = 44
	sparks.lifetime = 0.52
	sparks.direction = normal
	sparks.spread = 84
	sparks.initial_velocity_min = 3
	sparks.initial_velocity_max = 11
	sparks.gravity = Vector3.DOWN * 6
	sparks.damping_min = 5
	sparks.damping_max = 9
	sparks.particle_flag_align_y = true
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var streak := BoxMesh.new()
	streak.size = Vector3(0.024,0.24,0.024)
	var glow := _glow(Color(0.25,0.77,1))
	streak.material = glow
	sparks.mesh = streak
	parent.add_child(sparks)
	sparks.global_position = point
	sparks.emitting = true
	var tail := sparks.create_tween()
	tail.tween_property(glow, "albedo_color:a", 0.0, sparks.lifetime)
	tail.tween_callback(sparks.queue_free)

# One expanding shock shell and seven irregular plasma lobes. Their centers
# travel independently along the exposed hemisphere of the struck surface.
static func _cloud(parent: Node, point: Vector3, normal: Vector3, radius: float) -> void:
	var tangent := normal.cross(Vector3.RIGHT if absf(normal.y) > 0.9 else Vector3.UP).normalized()
	var phase := randf() * TAU
	for i in 8:
		var shell := i == 0
		var central := i == 1
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/ion_cloud.gdshader")
		mat.set_shader_parameter("shell", shell)
		mat.set_shader_parameter("seed", phase + 1.7 * i)
		var puff := _mesh(parent, _cloud_mesh, point, mat)
		puff.name = "IonShell" if shell else "Plasma%d" % i
		puff.extra_cull_margin = 1.2
		puff.scale = Vector3.ONE * 0.07
		var outward := tangent.rotated(normal, phase + i * TAU / 6.0)
		var drift := normal * 0.36 if central else outward * 0.42 + normal * randf_range(0.13, 0.43)
		var size := 0.46 if central else randf_range(0.20, 0.33)
		var life := randf_range(0.48, 0.64)
		if shell:
			drift = normal * 0.035
			size = 0.94
			life = 0.44
		var blast := puff.create_tween().set_parallel()
		blast.tween_property(puff, "scale", Vector3.ONE * radius * size, life).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		blast.tween_property(puff, "global_position", point + drift * radius, life).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		blast.tween_method(func(t: float): mat.set_shader_parameter("progress", t), 0.0, 1.0, life)
		blast.chain().tween_callback(puff.queue_free)
