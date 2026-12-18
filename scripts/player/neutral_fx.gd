extends RefCounted

const Water := preload("res://scripts/water_fx.gd")
const VIEW_SHADER := preload("res://shaders/neutral_view.gdshader")
static var _filament: SphereMesh


# World effects belong to their caster for teardown but don't inherit motion.
static func anchor(parent: Node, label: String, pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = label
	root.top_level = true
	parent.add_child(root)
	root.global_position = pos
	return root


static func burst(root: Node3D, mesh: Mesh, tint: Color, count: int, speed: float,
		spread: float, gravity: float, size: float, lifetime: float) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.93
	p.mesh = mesh
	p.amount = count
	p.lifetime = lifetime
	p.direction = Vector3.UP
	p.spread = spread
	p.gravity = Vector3.DOWN * gravity
	p.initial_velocity_min = speed * 0.48
	p.initial_velocity_max = speed
	p.scale_amount_min = size * 0.4
	p.scale_amount_max = size
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	p.emission_sphere_radius = 0.18
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fade := Gradient.new()
	fade.colors = PackedColorArray([tint, Color(tint, 0)])
	p.color_ramp = fade
	root.add_child(p)
	p.emitting = true


static func launch(parent: Node, pos: Vector3, wet: bool) -> Node3D:
	var root := anchor(parent, "ForceBreach" if wet else "ForceDust", pos + Vector3.UP * 0.08)
	if wet:
		burst(root, Water.drops(), Color("d6faff"), 52, 9.5, 29, 18, 0.95, 1.1)
		burst(root, Water.spray(), Color.WHITE, 38, 6.2, 59, 14, 0.14, 0.86)
		burst(root, Water.mist(), Color("a6e9ff99"), 12, 3.8, 42, 3, 1.25, 0.8)
		var ring := MeshInstance3D.new()
		ring.mesh = Water.ring()
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.rotation.x = -PI / 2
		ring.scale = Vector3.ONE * 2.5
		var material := ShaderMaterial.new()
		material.shader = Water.RIPPLE_SHADER
		material.set_shader_parameter("seed", randf())
		ring.material_override = material
		root.add_child(ring)
		ring.create_tween().tween_method(func(t: float): material.set_shader_parameter("progress", t), 0.0, 1.0, 1.05)
	else:
		burst(root, Water.mist(), Color("d9a371b0"), 20, 2.55, 86, 1.4, 1.15, 0.64)
		burst(root, Water.mist(), Color("ffe3ae78"), 7, 2.1, 38, 1.5, 0.72, 0.45)
	var lifespan := root.create_tween()
	lifespan.tween_interval(1.25 if wet else 0.75)
	lifespan.tween_callback(root.queue_free)
	return root


static func filament() -> SphereMesh:
	if _filament == null:
		_filament = SphereMesh.new()
		_filament.radial_segments = 8
		_filament.rings = 4
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_color = Color("67ddffc0")
		_filament.material = mat
	return _filament


# Only copy the visible geometry. No collision, scripts, lights or pickup state.
static func copy_model(source: Node3D, parent: Node3D) -> void:
	if source is MeshInstance3D and source.mesh:
		var copy := MeshInstance3D.new()
		copy.mesh = source.mesh
		copy.material_override = source.material_override
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(copy)
		for i in source.get_surface_override_material_count():
			copy.set_surface_override_material(i, source.get_surface_override_material(i))
	for child in source.get_children():
		if child is Node3D and child.visible and not child is Light3D:
			var part := Node3D.new()
			parent.add_child(part)
			part.transform = child.transform
			copy_model(child, part)


static func pull(caster: Node3D, start: Vector3, model: Node3D) -> Node3D:
	var root := anchor(caster, "ForcePull", start)
	var pivot := Node3D.new()
	root.add_child(pivot)
	if model:
		copy_model(model, pivot)
	for i in 3:
		var line := MeshInstance3D.new()
		line.mesh = filament()
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(line)
	var duration := clampf(start.distance_to(caster.global_position) / 32.0, 0.24, 0.62)
	var tw := root.create_tween()
	tw.tween_method(func(t: float):
		var end := caster.global_transform * Vector3(0.23, 1.15, -0.36)
		var delta := end - start
		var forward := delta.normalized()
		var right := forward.cross(Vector3.UP).normalized()
		var up := right.cross(forward)
		var bend := sin(t * PI)
		pivot.position = delta * t + Vector3.UP * bend * 0.48
		pivot.rotation = Vector3(t * 1.7, t * TAU, bend * 0.6)
		pivot.scale = Vector3.ONE * maxf(0.001, 1.0 - smoothstep(0.63, 1.0, t))
		for i in 3:
			var line := root.get_child(i+1) as MeshInstance3D
			var angle := i * TAU / 3 + t * PI
			var length := minf(2.4, delta.length() * 0.38) * bend
			# Fan the tails out slightly so a caster looking down the path
			# sees converging streaks rather than three end-on dots.
			var radial := up * cos(angle) + right * sin(angle)
			var tail := forward * length - radial * (0.42 * bend)
			line.position = pivot.position - tail * 0.5 + radial * 0.16 * bend
			line.visible = tail.length_squared() > 0.00001
			if line.visible:
				line.quaternion = Quaternion(Vector3.UP, tail.normalized())
				var width := 0.018 + 0.024 * bend
				line.scale = Vector3(width, tail.length() * 0.5, width)
	, 0.0, 1.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(root.queue_free)
	return root


static func overlay(parent: Node) -> ColorRect:
	var layer := ColorRect.new()
	layer.name = "NeutralVision"
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = VIEW_SHADER
	layer.material = mat
	parent.add_child(layer)
	parent.move_child(layer, 0)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return layer


static func streaks(canvas: Control, size: Vector2, strength: float) -> void:
	if strength < 0.02:
		return
	var clock := Time.get_ticks_msec() * 0.001
	for i in 32:
		var phase := fposmod(i * 0.618 + clock * (1.4 + 0.23 * (i % 5)), 1.0)
		var slope := fposmod(i * 0.347, 1.0) - 0.5
		var ray := Vector2(size.x * (0.5 if i % 2 else -0.5), size.y * slope)
		var start := size * 0.5 + ray * (0.62 + phase * 0.41)
		var alpha := strength * sin(phase * PI) * (0.12 + 0.05 * (i % 4))
		canvas.draw_line(start, start + ray * (0.034 + strength * 0.078), Color(0.62, 0.9, 1.0, alpha), 1.7, true)


static func markers(canvas: Control, camera: Camera3D, contacts: Array) -> void:
	if camera == null:
		return
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
	for target in contacts:
		if not is_instance_valid(target) or not target.is_inside_tree():
			continue
		var character: bool = target.is_in_group("players")
		if character and target.is_dead:
			continue
		var point: Vector3 = target.global_position + Vector3.UP * (1.1 if character else 0.0)
		if not camera.is_position_in_frustum(point):
			continue
		var center := camera.unproject_position(point)
		var color := Color("83f6ff") if character else Color("ffcc65")
		var radius := 16.0 + pulse * 3.0
		if character:
			var height := center.distance_to(camera.unproject_position(point + Vector3.UP * 0.85))
			radius = clampf(height * 0.54, 14, 74)
		for i in 4:
			var angle := i * PI / 2.0
			canvas.draw_arc(center, radius, angle+0.31, angle+1.26, 10, Color(0,0,0,0.66), 4, true)
			canvas.draw_arc(center, radius, angle+0.31, angle+1.26, 10, color, 2, true)
		if not character:
			for i in 4:
				var arm := Vector2.RIGHT.rotated(i * PI * 0.5)
				canvas.draw_line(center + arm * 7, center + arm.orthogonal() * 7, color, 2, true)
