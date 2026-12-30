extends Node3D

const WaterFX := preload("res://scripts/water_fx.gd")
const JKAudio := preload("res://scripts/audio/jk_audio.gd")
const SCORCH_SHADER := preload("res://shaders/blaster_scorch.gdshader")
const BURST_SHADER := preload("res://shaders/plasma_impact_burst.gdshader")
const MAX_SCORCH_MARKS := 45

static var _active_scorches: Array[Node] = []

# Classic Star Wars glowing plasma blaster bolt with swept hit detection,
# animated cooling scorch craters, impact flash, smoke, sparks & water steam-splashes!
var velocity: Vector3 = Vector3.ZERO
var bolt_color: Color = Color(1.0, 0.14, 0.08)
var damage: float = 18.0
var shooter_rid: RID
var attacker_peer_id: int = 0
var weapon_name: String = "Blaster"
var _life: float = 2.6
var wall_bounces := 0
var _deflected := false


func setup(start_pos: Vector3, dir: Vector3, speed: float, p_color: Color, p_damage: float, p_shooter_rid: RID, p_attacker_id: int = 0, p_weapon_name: String = "Blaster") -> void:
	add_to_group("force_projectile")
	global_position = start_pos
	velocity = dir.normalized() * speed
	bolt_color = p_color
	damage = p_damage
	shooter_rid = p_shooter_rid
	attacker_peer_id = p_attacker_id
	weapon_name = p_weapon_name
	look_at(start_pos + dir.normalized(), Vector3.UP if absf(dir.normalized().y) < 0.98 else Vector3.RIGHT)
	_build_visual()


func _build_visual() -> void:
	# Hot white-yellow inner laser core
	var core := MeshInstance3D.new()
	var core_mesh := CapsuleMesh.new()
	core_mesh.radius = 0.018
	core_mesh.height = 1.15
	core_mesh.radial_segments = 8
	core_mesh.rings = 2
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(1.0, 0.96, 0.88, 1.0)
	core_mat.emission_enabled = true
	core_mat.emission = Color(1.0, 0.95, 0.85, 1.0)
	core_mat.emission_energy_multiplier = 3.5
	core.mesh = core_mesh
	core.material_override = core_mat
	core.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(core)

	# Glowing crimson-red outer aura (additive)
	var aura := MeshInstance3D.new()
	var aura_mesh := CapsuleMesh.new()
	aura_mesh.radius = 0.052
	aura_mesh.height = 1.28
	aura_mesh.radial_segments = 8
	aura_mesh.rings = 2
	var aura_mat := StandardMaterial3D.new()
	aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	aura_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	aura_mat.albedo_color = Color(bolt_color.r, bolt_color.g, bolt_color.b, 0.62)
	aura.mesh = aura_mesh
	aura.material_override = aura_mat
	aura.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(aura)

	# Dynamic red glow that lights up canyon walls as the bolt streaks past!
	var light := OmniLight3D.new()
	light.light_color = bolt_color
	light.light_energy = 1.6
	light.omni_range = 4.5
	light.shadow_enabled = false
	add_child(light)


func _physics_process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return

	# The reflected tail is cosmetic. It cannot deal damage a second time.
	if _deflected:
		global_position += velocity * delta
		return
	var from_pos := global_position
	var to_pos := from_pos + velocity * delta

	var space := get_world_3d().direct_space_state
	if space != null:
		var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos)
		query.collide_with_bodies = true
		query.collide_with_areas = true
		if shooter_rid.is_valid():
			query.exclude = [shooter_rid]
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			var hit_pos: Vector3 = hit["position"]
			var hit_normal: Vector3 = hit["normal"]
			var collider: Object = hit["collider"]

			if collider is Area3D and (collider as Area3D).get_meta("is_water", false):
				var surface_y: float = float((collider as Area3D).get_meta("surface_y", hit_pos.y))
				var splash_pos := Vector3(hit_pos.x, surface_y + 0.03, hit_pos.z)
				_spawn_water_impact(splash_pos)
				queue_free()
				return

			var hit_player := false
			if collider != null and collider.has_method("take_damage"):
				var force := (collider as Node).get_node_or_null("ForceSystem")
				if force != null and force.deflects_blaster():
					force.deflection_visual(hit_pos)
					_impact_sound("ricochet03.wav" if weapon_name == "E-11 Rifle" else "ricochet01.wav", hit_pos, -6.0)
					_deflected = true
					_life = 0.09
					velocity = velocity.bounce(hit_normal)
					global_position = hit_pos
					var dir := velocity.normalized()
					look_at(hit_pos + dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
					return
				collider.call("take_damage", damage, attacker_peer_id, weapon_name)
				hit_player = true

			if not hit_player and wall_bounces > 0 and (collider is StaticBody3D or collider is CSGShape3D) and hit_normal.is_normalized():
				wall_bounces -= 1
				velocity = velocity.bounce(hit_normal)
				global_position = hit_pos + hit_normal * 0.025
				var reflected := velocity.normalized()
				look_at(global_position + reflected, Vector3.UP if absf(reflected.y) < 0.98 else Vector3.RIGHT)
				_impact_sound("ricochet03.wav", hit_pos, -5.0)
				return
			_spawn_solid_impact(hit_pos, hit_normal, not hit_player)
			queue_free()
			return

	global_position = to_pos


func _spawn_solid_impact(pos: Vector3, normal: Vector3, place_scorch: bool) -> void:
	var root := get_tree().current_scene
	if root == null:
		return

	# 1. Animated cooling Star Wars blaster scorch crater on walls & floors!
	if place_scorch:
		_impact_sound("shothit02.wav", pos, -8.0)
		_spawn_scorch_mark(root, pos + normal * 0.014, normal)

	# 2. Star Wars plasma starburst explosion billboard + brief dynamic OmniLight3D
	var flash_holder := Node3D.new()
	root.add_child(flash_holder)
	flash_holder.global_position = pos + normal * 0.08

	var burst_quad := MeshInstance3D.new()
	var bq_mesh := QuadMesh.new()
	bq_mesh.size = Vector2(0.92, 0.92)
	burst_quad.mesh = bq_mesh
	var bq_mat := ShaderMaterial.new()
	bq_mat.shader = BURST_SHADER
	bq_mat.set_shader_parameter("progress", 0.0)
	bq_mat.set_shader_parameter("seed", randf_range(0.0, 50.0))
	bq_mat.set_shader_parameter("burst_color", Vector3(1.0, 0.44, 0.10))
	burst_quad.material_override = bq_mat
	burst_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash_holder.add_child(burst_quad)

	var flash_light := OmniLight3D.new()
	flash_light.light_color = Color(1.0, 0.45, 0.14, 1.0)
	flash_light.light_energy = 3.6
	flash_light.omni_range = 4.8
	flash_light.shadow_enabled = false
	flash_holder.add_child(flash_light)

	var tw := flash_holder.create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(v: float): bq_mat.set_shader_parameter("progress", v), 0.0, 1.0, 0.18)
	tw.tween_property(flash_light, "light_energy", 0.0, 0.16)
	tw.chain().tween_callback(flash_holder.queue_free)

	# 3. Velocity-aligned elongated glowing plasma spark streaks (no round marbles!)
	var sparks := CPUParticles3D.new()
	sparks.emitting = false
	sparks.one_shot = true
	sparks.explosiveness = 0.96
	sparks.amount = 24
	sparks.lifetime = 0.42
	sparks.particle_flag_align_y = true
	sparks.direction = normal
	sparks.spread = 68.0
	sparks.initial_velocity_min = 4.2
	sparks.initial_velocity_max = 12.5
	sparks.gravity = Vector3(0.0, -16.0, 0.0)
	sparks.scale_amount_min = 0.65
	sparks.scale_amount_max = 1.25

	var sp_grad := Gradient.new()
	sp_grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	sp_grad.colors = PackedColorArray([
		Color(1.0, 0.96, 0.78, 1.0),
		Color(1.0, 0.52, 0.12, 0.95),
		Color(0.95, 0.18, 0.02, 0.0),
	])
	sparks.color_ramp = sp_grad

	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.014, 0.16, 0.014)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.vertex_color_use_as_albedo = true
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark_mesh.material = smat
	sparks.mesh = spark_mesh

	root.add_child(sparks)
	sparks.global_position = pos + normal * 0.04
	sparks.emitting = true
	root.get_tree().create_timer(0.75).timeout.connect(sparks.queue_free)

	# 4. Soft wispy curling scorch smoke drifting off the hot crater (billboarded fBM puffs!)
	var smoke := _make_soft_puff_particles(
		9, 1.35, (normal * 0.35 + Vector3.UP).normalized(), 26.0,
		0.35, 0.95, Vector3(0.0, 0.32, 0.0),
		0.32, 0.55,
		Color(0.62, 0.58, 0.54, 0.44),
		Color(0.76, 0.72, 0.68, 0.0)
	)
	root.add_child(smoke)
	smoke.global_position = pos + normal * 0.06
	smoke.emitting = true
	root.get_tree().create_timer(1.75).timeout.connect(smoke.queue_free)


func _spawn_scorch_mark(root: Node, pos: Vector3, normal: Vector3) -> void:
	# Prune oldest scorch marks if over budget so Intel UHD stays locked at 60 FPS
	while _active_scorches.size() >= MAX_SCORCH_MARKS:
		var oldest: Node = _active_scorches.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()

	var scorch := MeshInstance3D.new()
	var quad := QuadMesh.new()
	var sz := randf_range(0.28, 0.42)
	quad.size = Vector2(sz, sz)
	scorch.mesh = quad
	scorch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat := ShaderMaterial.new()
	mat.shader = SCORCH_SHADER
	mat.set_shader_parameter("heat", 1.0)
	mat.set_shader_parameter("fade", 1.0)
	mat.set_shader_parameter("seed", randf_range(0.0, 50.0))
	scorch.material_override = mat

	root.add_child(scorch)
	scorch.global_position = pos
	var up_ref := Vector3.UP if absf(normal.y) < 0.95 else Vector3.FORWARD
	scorch.look_at(pos - normal, up_ref)
	scorch.rotate_object_local(Vector3.FORWARD, randf_range(0.0, TAU))

	_active_scorches.append(scorch)

	# Animate molten orange core cooling into charred black carbon, then fade away cleanly!
	var tw := scorch.create_tween()
	tw.tween_method(func(v: float): mat.set_shader_parameter("heat", v), 1.0, 0.0, 1.8)
	tw.tween_interval(15.0)
	tw.tween_method(func(v: float): mat.set_shader_parameter("fade", v), 1.0, 0.0, 3.0)
	tw.tween_callback(func():
		_active_scorches.erase(scorch)
		if is_instance_valid(scorch):
			scorch.queue_free()
	)


func _spawn_water_impact(pos: Vector3) -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	get_tree().call_group("force_water", "add_water_wave", pos, Vector2.ZERO, 0.55, 0.65)

	# 1. Organic broken-crest expanding multi-wave ripples flat on the pool surface (NOT plain circles!)
	var ring := MeshInstance3D.new()
	ring.mesh = WaterFX.ring()
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rmat := ShaderMaterial.new()
	rmat.shader = WaterFX.RIPPLE_SHADER
	rmat.set_shader_parameter("progress", 0.0)
	rmat.set_shader_parameter("seed", randf_range(0.0, 60.0))
	ring.material_override = rmat

	root.add_child(ring)
	ring.global_position = pos
	ring.rotation_degrees = Vector3(-90.0, randf_range(0.0, 360.0), 0.0)

	var tw := ring.create_tween()
	tw.tween_method(func(v: float): rmat.set_shader_parameter("progress", v), 0.0, 1.0, 1.25)
	tw.tween_callback(ring.queue_free)

	# 2a. Velocity-aligned glistening water-droplet streaks arcing up & splashing down (no marbles!)
	var splash := CPUParticles3D.new()
	splash.emitting = false
	splash.one_shot = true
	splash.explosiveness = 0.92
	splash.amount = 28
	splash.lifetime = 0.68
	splash.particle_flag_align_y = true
	splash.direction = Vector3.UP
	splash.spread = 34.0
	splash.initial_velocity_min = 3.8
	splash.initial_velocity_max = 8.4
	splash.gravity = Vector3(0.0, -16.5, 0.0)
	splash.scale_amount_min = 0.7
	splash.scale_amount_max = 1.35

	var drop_grad := Gradient.new()
	drop_grad.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	drop_grad.colors = PackedColorArray([
		Color(0.88, 0.98, 1.0, 0.90),
		Color(0.70, 0.93, 0.98, 0.65),
		Color(0.65, 0.92, 0.98, 0.0),
	])
	splash.color_ramp = drop_grad

	splash.mesh = WaterFX.drops()

	root.add_child(splash)
	splash.global_position = pos
	splash.emitting = true
	root.get_tree().create_timer(1.1).timeout.connect(splash.queue_free)

	# 2b. Fast frothy seafoam spray crown shooting straight up from the water impact!
	var crown := _make_soft_puff_particles(
		10, 0.55, Vector3.UP, 24.0,
		2.4, 5.2, Vector3(0.0, -9.5, 0.0),
		0.32, 0.68,
		Color(0.88, 0.98, 1.0, 0.78),
		Color(0.80, 0.96, 1.0, 0.0)
	)
	root.add_child(crown)
	crown.global_position = pos + Vector3(0.0, 0.04, 0.0)
	crown.emitting = true
	root.get_tree().create_timer(0.9).timeout.connect(crown.queue_free)

	# 3. Soft wispy laser-hits-water steam puff rising cleanly above the splash!
	var steam := _make_soft_puff_particles(
		11, 1.25, Vector3.UP, 38.0,
		0.65, 1.75, Vector3(0.0, 0.28, 0.0),
		0.45, 0.85,
		Color(0.92, 0.98, 1.0, 0.52),
		Color(0.95, 0.99, 1.0, 0.0)
	)
	root.add_child(steam)
	steam.global_position = pos + Vector3(0.0, 0.08, 0.0)
	steam.emitting = true
	root.get_tree().create_timer(1.6).timeout.connect(steam.queue_free)

	# 4. Crisp 3D spatial water splash sound (if OG sounds are extracted)
	_impact_sound("water_splash.wav", pos, -6.0, randf_range(1.18, 1.38))


func _impact_sound(sound: String, pos: Vector3, gain: float, pitch := 1.0) -> void:
	var root := get_tree().current_scene
	if not root:
		return
	var wav := JKAudio.load_wav(sound)
	if wav != null:
		var sfx := AudioStreamPlayer3D.new()
		sfx.bus = &"SFX"
		sfx.stream = wav
		sfx.volume_db = gain
		sfx.pitch_scale = pitch
		sfx.max_distance = 32.0
		root.add_child(sfx)
		sfx.global_position = pos
		sfx.play()
		sfx.finished.connect(sfx.queue_free)


func _make_soft_puff_particles(
	count: int,
	life: float,
	dir: Vector3,
	spread_deg: float,
	vmin: float,
	vmax: float,
	grav: Vector3,
	smin: float,
	smax: float,
	col_start: Color,
	col_end: Color
) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.68
	p.amount = count
	p.lifetime = life
	p.direction = dir
	p.spread = spread_deg
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.gravity = grav
	p.damping_min = 0.6
	p.damping_max = 1.2
	p.scale_amount_min = smin
	p.scale_amount_max = smax

	# Smooth expansion from tight crater origin -> wide dissipating wisp
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.35))
	sc.add_point(Vector2(0.35, 0.85))
	sc.add_point(Vector2(1.0, 1.45))
	p.scale_amount_curve = sc

	# Smooth fade-in then soft fade-out to zero alpha
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.16, 0.62, 1.0])
	grad.colors = PackedColorArray([
		Color(col_start.r, col_start.g, col_start.b, 0.0),
		col_start,
		Color(col_start.r, col_start.g, col_start.b, col_start.a * 0.55),
		col_end,
	])
	p.color_ramp = grad

	p.mesh = WaterFX.mist()
	return p
