extends Node3D

const JKAudio := preload("res://scripts/audio/jk_audio.gd")
const SCORCH_SHADER := preload("res://shaders/blaster_scorch.gdshader")
const SMOKE_SHADER := preload("res://shaders/soft_smoke_puff.gdshader")
const BURST_SHADER := preload("res://shaders/plasma_impact_burst.gdshader")
const RIPPLE_SHADER := preload("res://shaders/water_ripple_ring.gdshader")

# Classic Star Wars Thermal Detonator:
# Kinematic bouncing sphere with blinking red LED, 1.8s fuse, and huge shockwave explosion!
var velocity: Vector3 = Vector3.ZERO
var gravity: float = 19.0
var fuse_time: float = 1.85
var blast_radius: float = 7.5
var max_damage: float = 85.0
var thrower_rid: RID

var _led_mat: StandardMaterial3D
var _led_light: OmniLight3D
var _blink_t: float = 0.0
var _exploded: bool = false


func setup(start_pos: Vector3, init_vel: Vector3, p_thrower_rid: RID) -> void:
	global_position = start_pos
	velocity = init_vel
	thrower_rid = p_thrower_rid
	_build_visual()


func _build_visual() -> void:
	# Metallic silver Star Wars Thermal Detonator sphere
	var body := MeshInstance3D.new()
	var smesh := SphereMesh.new()
	smesh.radius = 0.075
	smesh.height = 0.15
	smesh.radial_segments = 14
	smesh.rings = 8
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.62, 0.66, 0.70, 1.0)
	smat.metallic = 0.90
	smat.roughness = 0.28
	body.mesh = smesh
	body.material_override = smat
	add_child(body)

	# Dark equatorial seam band
	var band := MeshInstance3D.new()
	var bmesh := CylinderMesh.new()
	bmesh.top_radius = 0.078
	bmesh.bottom_radius = 0.078
	bmesh.height = 0.022
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.14, 0.15, 0.17, 1.0)
	bmat.metallic = 0.65
	bmat.roughness = 0.45
	band.mesh = bmesh
	band.material_override = bmat
	add_child(band)

	# Blinking red activation LED
	var led := MeshInstance3D.new()
	var lmesh := SphereMesh.new()
	lmesh.radius = 0.022
	lmesh.height = 0.044
	_led_mat = StandardMaterial3D.new()
	_led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_led_mat.albedo_color = Color(1.0, 0.15, 0.08, 1.0)
	_led_mat.emission_enabled = true
	_led_mat.emission = Color(1.0, 0.15, 0.05, 1.0)
	_led_mat.emission_energy_multiplier = 4.0
	led.mesh = lmesh
	led.material_override = _led_mat
	led.position = Vector3(0.0, 0.068, 0.0)
	add_child(led)

	_led_light = OmniLight3D.new()
	_led_light.light_color = Color(1.0, 0.2, 0.08, 1.0)
	_led_light.light_energy = 1.6
	_led_light.omni_range = 3.2
	_led_light.shadow_enabled = false
	add_child(_led_light)


func _physics_process(delta: float) -> void:
	if _exploded:
		return

	fuse_time -= delta
	_blink_t += delta * (18.0 if fuse_time < 0.55 else 8.0)
	var blink_on := sin(_blink_t) > 0.0
	if _led_mat != null:
		_led_mat.albedo_color = Color(1.0, 0.18, 0.08, 1.0) if blink_on else Color(0.25, 0.04, 0.02, 1.0)
	if _led_light != null:
		_led_light.light_energy = 2.0 if blink_on else 0.15

	if fuse_time <= 0.0:
		_detonate()
		return

	velocity.y -= gravity * delta
	rotate_x(velocity.length() * delta * 1.4)
	rotate_z(velocity.length() * delta * 0.9)

	var from_pos := global_position
	var to_pos := from_pos + velocity * delta
	var space := get_world_3d().direct_space_state
	if space != null:
		var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos)
		query.collide_with_bodies = true
		query.collide_with_areas = false
		if thrower_rid.is_valid():
			query.exclude = [thrower_rid]
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			var hit_pos: Vector3 = hit["position"]
			var hit_n: Vector3 = hit["normal"]
			global_position = hit_pos + hit_n * 0.08
			velocity = velocity.bounce(hit_n) * 0.46
			if velocity.length() < 0.6 and hit_n.y > 0.65:
				velocity = Vector3.ZERO
			return

	global_position = to_pos


func _detonate() -> void:
	_exploded = true
	var root := get_tree().current_scene
	if root == null:
		queue_free()
		return

	var pos := global_position

	# 1. Splash damage & knockback to all players within blast_radius
	for node in get_tree().get_nodes_in_group("players"):
		if node is Node3D:
			var dist := (node as Node3D).global_position.distance_to(pos)
			if dist < blast_radius:
				var falloff := clampf(1.0 - (dist / blast_radius), 0.15, 1.0)
				if node.has_method("take_damage"):
					node.call("take_damage", max_damage * falloff)
				if node is CharacterBody3D:
					var push_dir := ((node as Node3D).global_position + Vector3(0.0, 0.8, 0.0) - pos).normalized()
					(node as CharacterBody3D).velocity += push_dir * (11.5 * falloff)

	# 2. Big Star Wars Thermal Detonator starburst + flash light
	var holder := Node3D.new()
	root.add_child(holder)
	holder.global_position = pos + Vector3(0.0, 0.25, 0.0)

	var burst := MeshInstance3D.new()
	var bq := QuadMesh.new()
	bq.size = Vector2(4.2, 4.2)
	burst.mesh = bq
	var bmat := ShaderMaterial.new()
	bmat.shader = BURST_SHADER
	bmat.set_shader_parameter("progress", 0.0)
	bmat.set_shader_parameter("seed", randf_range(0.0, 50.0))
	bmat.set_shader_parameter("burst_color", Vector3(1.0, 0.52, 0.14))
	burst.material_override = bmat
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(burst)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.56, 0.22, 1.0)
	light.light_energy = 7.5
	light.omni_range = 14.0
	light.shadow_enabled = false
	holder.add_child(light)

	var tw := holder.create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(v: float): bmat.set_shader_parameter("progress", v), 0.0, 1.0, 0.36)
	tw.tween_property(light, "light_energy", 0.0, 0.42)
	tw.chain().tween_callback(holder.queue_free)

	# 3. Ground blast scorch crater if near a floor
	var space := get_world_3d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0.0, 0.3, 0.0), pos - Vector3(0.0, 1.8, 0.0))
		var ghit := space.intersect_ray(q)
		if not ghit.is_empty():
			var scorch := MeshInstance3D.new()
			var sq := QuadMesh.new()
			sq.size = Vector2(2.4, 2.4)
			scorch.mesh = sq
			scorch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var scmat := ShaderMaterial.new()
			scmat.shader = SCORCH_SHADER
			scmat.set_shader_parameter("heat", 1.0)
			scmat.set_shader_parameter("fade", 1.0)
			scmat.set_shader_parameter("seed", randf_range(0.0, 50.0))
			scorch.material_override = scmat
			root.add_child(scorch)
			var gp: Vector3 = ghit["position"]
			var gn: Vector3 = ghit["normal"]
			scorch.global_position = gp + gn * 0.02
			var up_ref := Vector3.UP if absf(gn.y) < 0.95 else Vector3.FORWARD
			scorch.look_at(scorch.global_position - gn, up_ref)
			var stw := scorch.create_tween()
			stw.tween_method(func(v: float): scmat.set_shader_parameter("heat", v), 1.0, 0.0, 2.8)
			stw.tween_interval(14.0)
			stw.tween_method(func(v: float): scmat.set_shader_parameter("fade", v), 1.0, 0.0, 3.0)
			stw.tween_callback(scorch.queue_free)

	# 4. Fiery flying spark streaks
	var sparks := CPUParticles3D.new()
	sparks.emitting = false
	sparks.one_shot = true
	sparks.explosiveness = 0.96
	sparks.amount = 42
	sparks.lifetime = 0.65
	sparks.particle_flag_align_y = true
	sparks.direction = Vector3.UP
	sparks.spread = 85.0
	sparks.initial_velocity_min = 6.0
	sparks.initial_velocity_max = 16.0
	sparks.gravity = Vector3(0.0, -16.0, 0.0)
	sparks.scale_amount_min = 0.8
	sparks.scale_amount_max = 1.6
	var sp_grad := Gradient.new()
	sp_grad.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	sp_grad.colors = PackedColorArray([Color(1.0, 0.96, 0.78, 1.0), Color(1.0, 0.48, 0.10, 0.95), Color(0.85, 0.14, 0.02, 0.0)])
	sparks.color_ramp = sp_grad
	var sp_mesh := BoxMesh.new()
	sp_mesh.size = Vector3(0.022, 0.28, 0.022)
	var sp_mat := StandardMaterial3D.new()
	sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sp_mat.vertex_color_use_as_albedo = true
	sp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sp_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sp_mesh.material = sp_mat
	sparks.mesh = sp_mesh
	root.add_child(sparks)
	sparks.global_position = pos + Vector3(0.0, 0.2, 0.0)
	sparks.emitting = true
	root.get_tree().create_timer(1.0).timeout.connect(sparks.queue_free)

	# 5. Billowing wispy explosion smoke cloud
	var smoke := CPUParticles3D.new()
	smoke.emitting = false
	smoke.one_shot = true
	smoke.explosiveness = 0.82
	smoke.amount = 18
	smoke.lifetime = 2.1
	smoke.direction = Vector3.UP
	smoke.spread = 62.0
	smoke.initial_velocity_min = 1.4
	smoke.initial_velocity_max = 4.2
	smoke.gravity = Vector3(0.0, 0.45, 0.0)
	smoke.damping_min = 0.8
	smoke.damping_max = 1.5
	smoke.scale_amount_min = 1.1
	smoke.scale_amount_max = 2.2
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.35))
	sc.add_point(Vector2(0.35, 1.0))
	sc.add_point(Vector2(1.0, 1.7))
	smoke.scale_amount_curve = sc
	var sgrad := Gradient.new()
	sgrad.offsets = PackedFloat32Array([0.0, 0.15, 0.65, 1.0])
	sgrad.colors = PackedColorArray([Color(0.95, 0.55, 0.25, 0.0), Color(0.38, 0.34, 0.30, 0.58), Color(0.50, 0.46, 0.42, 0.30), Color(0.65, 0.62, 0.58, 0.0)])
	smoke.color_ramp = sgrad
	var squad := QuadMesh.new()
	squad.size = Vector2(1.0, 1.0)
	var smat_sh := ShaderMaterial.new()
	smat_sh.shader = SMOKE_SHADER
	squad.material = smat_sh
	smoke.mesh = squad
	root.add_child(smoke)
	smoke.global_position = pos + Vector3(0.0, 0.25, 0.0)
	smoke.emitting = true
	root.get_tree().create_timer(2.6).timeout.connect(smoke.queue_free)

	# 6. Loud 3D explosion audio (OG explosion WAV or built-in synth fallback!)
	var wav := JKAudio.load_wav("explosion.wav", false)
	if wav != null:
		var sfx := AudioStreamPlayer3D.new()
		sfx.stream = wav
		sfx.volume_db = 2.0
		sfx.max_distance = 65.0
		root.add_child(sfx)
		sfx.global_position = pos
		sfx.play()
		sfx.finished.connect(sfx.queue_free)

	queue_free()
