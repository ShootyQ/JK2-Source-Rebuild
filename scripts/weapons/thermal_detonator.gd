extends Node3D

const JKAudio := preload("res://scripts/audio/jk_audio.gd")
const SCORCH_SHADER := preload("res://shaders/blaster_scorch.gdshader")
const SMOKE_SHADER := preload("res://shaders/soft_smoke_puff.gdshader")
const BURST_SHADER := preload("res://shaders/plasma_impact_burst.gdshader")
const RIPPLE_SHADER := preload("res://shaders/water_ripple_ring.gdshader")

const DETONATOR_GLB_PATH := "res://assets/models/weapons/thermal_D_playerhand.glb"

# Classic OG JK: Dark Forces II Thermal Detonator:
# - Custom 3D thermal_D_playerhand.glb sphere with glowing blinking red activation LED
# - Timed Mode (default): ~2.7s fuse, metallic bounces (td_bounce.wav), accelerating 3D warning beeps (td_beep.wav)
# - Impact Mode (RMB while charging G): explodes immediately on first contact!
var velocity: Vector3 = Vector3.ZERO
var gravity: float = 24.0
var fuse_time: float = 2.65
var impact_mode: bool = false
var blast_radius: float = 8.5
var max_damage: float = 95.0
var thrower_rid: RID

var _led_mat: StandardMaterial3D
var _led_light: OmniLight3D
var _beep_timer: float = 0.08
var _led_on_timer: float = 0.0
var _exploded: bool = false
var _bounce_cooldown: float = 0.0


func setup(start_pos: Vector3, init_vel: Vector3, p_thrower_rid: RID, p_impact_mode: bool = false) -> void:
	global_position = start_pos
	velocity = init_vel
	thrower_rid = p_thrower_rid
	impact_mode = p_impact_mode
	fuse_time = 4.5 if impact_mode else 2.65
	_build_visual()


func _build_visual() -> void:
	var loaded_glb := false
	if ResourceLoader.exists(DETONATOR_GLB_PATH):
		var packed := load(DETONATOR_GLB_PATH) as PackedScene
		if packed != null:
			var inst := packed.instantiate()
			inst.scale = Vector3.ONE * 1.45
			_disable_shadows_recursive(inst)
			add_child(inst)
			loaded_glb = true

	if not loaded_glb:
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

	# Glowing blinking activation LED (red for Timed, bright amber-orange for Impact mode!)
	var led := MeshInstance3D.new()
	var lmesh := SphereMesh.new()
	lmesh.radius = 0.020
	lmesh.height = 0.040
	_led_mat = StandardMaterial3D.new()
	_led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var led_col := Color(1.0, 0.52, 0.08, 1.0) if impact_mode else Color(1.0, 0.15, 0.08, 1.0)
	_led_mat.albedo_color = led_col
	_led_mat.emission_enabled = true
	_led_mat.emission = led_col
	_led_mat.emission_energy_multiplier = 4.5
	led.mesh = lmesh
	led.material_override = _led_mat
	led.position = Vector3(0.0, 0.068, 0.0)
	led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(led)

	_led_light = OmniLight3D.new()
	_led_light.light_color = led_col
	_led_light.light_energy = 1.8
	_led_light.omni_range = 3.5
	_led_light.shadow_enabled = false
	add_child(_led_light)


func _disable_shadows_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_shadows_recursive(child)


func _play_3d_sfx(wav_name: String, pos: Vector3, vol_db: float, pitch: float, max_dist: float) -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	var wav := JKAudio.load_wav(wav_name, false)
	if wav == null:
		return
	var sfx := AudioStreamPlayer3D.new()
	sfx.stream = wav
	sfx.volume_db = vol_db
	sfx.pitch_scale = pitch
	sfx.max_distance = max_dist
	root.add_child(sfx)
	sfx.global_position = pos
	sfx.play()
	sfx.finished.connect(sfx.queue_free)


func _physics_process(delta: float) -> void:
	if _exploded:
		return

	if _bounce_cooldown > 0.0:
		_bounce_cooldown = maxf(0.0, _bounce_cooldown - delta)

	fuse_time -= delta

	# OG accelerating warning beep & synchronized red LED flash!
	_beep_timer -= delta
	if _beep_timer <= 0.0:
		var interval := 0.14 if (fuse_time < 0.85 or impact_mode) else (0.26 if fuse_time < 1.6 else 0.40)
		_beep_timer = interval
		_led_on_timer = interval * 0.52
		var pitch := 1.24 if (fuse_time < 0.85 or impact_mode) else 1.0
		_play_3d_sfx("td_beep.wav", global_position, -6.5, pitch, 24.0)

	if _led_on_timer > 0.0:
		_led_on_timer = maxf(0.0, _led_on_timer - delta)
	var blink_on := _led_on_timer > 0.0
	var hot_col := Color(1.0, 0.56, 0.10, 1.0) if impact_mode else Color(1.0, 0.18, 0.08, 1.0)
	if _led_mat != null:
		_led_mat.albedo_color = hot_col if blink_on else Color(0.24, 0.04, 0.02, 1.0)
		_led_mat.emission = hot_col if blink_on else Color(0.12, 0.02, 0.01, 1.0)
	if _led_light != null:
		_led_light.light_energy = 2.4 if blink_on else 0.15

	if fuse_time <= 0.0:
		_detonate()
		return

	velocity.y -= gravity * delta
	var spd := velocity.length()
	if spd > 0.25:
		rotate_x(spd * delta * 1.35)
		rotate_z(spd * delta * 0.85)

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
			if impact_mode:
				_detonate()
				return
			var pre_spd := velocity.length()
			velocity = velocity.bounce(hit_n) * 0.48
			if pre_spd > 1.8 and _bounce_cooldown <= 0.0:
				_bounce_cooldown = 0.10
				var vol := clampf(-12.0 + pre_spd * 0.55, -11.0, -2.0)
				_play_3d_sfx("td_bounce.wav", hit_pos, vol, randf_range(0.92, 1.12), 28.0)
			if velocity.length() < 0.75 and hit_n.y > 0.65:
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
					(node as CharacterBody3D).velocity += push_dir * (13.0 * falloff)

	# 2. Big Star Wars Thermal Detonator plasma fireball + starburst + concussion shockwave ring!
	var holder := Node3D.new()
	root.add_child(holder)
	holder.global_position = pos + Vector3(0.0, 0.28, 0.0)

	# 2a. Volumetric expanding plasma core sphere (white-hot -> fiery orange -> fades)
	var core := MeshInstance3D.new()
	var cmesh := SphereMesh.new()
	cmesh.radius = 0.55
	cmesh.height = 1.1
	cmesh.radial_segments = 16
	cmesh.rings = 10
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.albedo_color = Color(1.0, 0.88, 0.58, 0.95)
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cmat.no_depth_test = false
	cmesh.material = cmat
	core.mesh = cmesh
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(core)

	# 2b. Jagged plasma starburst billboard
	var burst := MeshInstance3D.new()
	var bq := QuadMesh.new()
	bq.size = Vector2(5.4, 5.4)
	burst.mesh = bq
	var bmat := ShaderMaterial.new()
	bmat.shader = BURST_SHADER
	bmat.set_shader_parameter("progress", 0.0)
	bmat.set_shader_parameter("seed", randf_range(0.0, 50.0))
	bmat.set_shader_parameter("burst_color", Vector3(1.0, 0.50, 0.12))
	burst.material_override = bmat
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(burst)

	# 2c. Expanding horizontal Star Wars concussion shockwave ring!
	var ring := MeshInstance3D.new()
	var rmesh := TorusMesh.new()
	rmesh.inner_radius = 0.82
	rmesh.outer_radius = 1.0
	rmesh.rings = 24
	rmesh.ring_segments = 8
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(1.0, 0.62, 0.22, 0.88)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rmesh.material = rmat
	ring.mesh = rmesh
	ring.scale = Vector3(0.35, 0.14, 0.35)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(ring)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.56, 0.20, 1.0)
	light.light_energy = 10.0
	light.omni_range = 18.0
	light.shadow_enabled = false
	holder.add_child(light)

	var tw := holder.create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(v: float): bmat.set_shader_parameter("progress", v), 0.0, 1.0, 0.42)
	tw.tween_property(core, "scale", Vector3.ONE * 3.8, 0.34).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(cmat, "albedo_color", Color(1.0, 0.32, 0.05, 0.0), 0.36)
	tw.tween_property(ring, "scale", Vector3(6.2, 0.10, 6.2), 0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(rmat, "albedo_color", Color(1.0, 0.42, 0.10, 0.0), 0.44)
	tw.tween_property(light, "light_energy", 0.0, 0.48)
	tw.chain().tween_callback(holder.queue_free)

	# 3. Ground blast scorch crater if near a floor
	var space := get_world_3d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0.0, 0.35, 0.0), pos - Vector3(0.0, 2.0, 0.0))
		var ghit := space.intersect_ray(q)
		if not ghit.is_empty():
			var scorch := MeshInstance3D.new()
			var sq := QuadMesh.new()
			sq.size = Vector2(3.2, 3.2)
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
			scorch.global_position = gp + gn * 0.025
			var up_ref := Vector3.UP if absf(gn.y) < 0.95 else Vector3.FORWARD
			scorch.look_at(scorch.global_position - gn, up_ref)
			var stw := scorch.create_tween()
			stw.tween_method(func(v: float): scmat.set_shader_parameter("heat", v), 1.0, 0.0, 3.4)
			stw.tween_interval(14.0)
			stw.tween_method(func(v: float): scmat.set_shader_parameter("fade", v), 1.0, 0.0, 3.0)
			stw.tween_callback(scorch.queue_free)

	# 4. Fiery flying spark streaks
	var sparks := CPUParticles3D.new()
	sparks.emitting = false
	sparks.one_shot = true
	sparks.explosiveness = 0.96
	sparks.amount = 56
	sparks.lifetime = 0.78
	sparks.particle_flag_align_y = true
	sparks.direction = Vector3.UP
	sparks.spread = 88.0
	sparks.initial_velocity_min = 7.0
	sparks.initial_velocity_max = 19.0
	sparks.gravity = Vector3(0.0, -16.0, 0.0)
	sparks.scale_amount_min = 0.85
	sparks.scale_amount_max = 1.75
	var sp_grad := Gradient.new()
	sp_grad.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	sp_grad.colors = PackedColorArray([Color(1.0, 0.96, 0.78, 1.0), Color(1.0, 0.48, 0.10, 0.95), Color(0.85, 0.14, 0.02, 0.0)])
	sparks.color_ramp = sp_grad
	var sp_mesh := BoxMesh.new()
	sp_mesh.size = Vector3(0.024, 0.32, 0.024)
	var sp_mat := StandardMaterial3D.new()
	sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sp_mat.vertex_color_use_as_albedo = true
	sp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sp_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sp_mesh.material = sp_mat
	sparks.mesh = sp_mesh
	root.add_child(sparks)
	sparks.global_position = pos + Vector3(0.0, 0.22, 0.0)
	sparks.emitting = true
	root.get_tree().create_timer(1.1).timeout.connect(sparks.queue_free)

	# 5. Billowing wispy explosion smoke cloud
	var smoke := CPUParticles3D.new()
	smoke.emitting = false
	smoke.one_shot = true
	smoke.explosiveness = 0.84
	smoke.amount = 22
	smoke.lifetime = 2.4
	smoke.direction = Vector3.UP
	smoke.spread = 65.0
	smoke.initial_velocity_min = 1.6
	smoke.initial_velocity_max = 4.8
	smoke.gravity = Vector3(0.0, 0.55, 0.0)
	smoke.damping_min = 0.8
	smoke.damping_max = 1.5
	smoke.scale_amount_min = 1.25
	smoke.scale_amount_max = 2.5
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.35))
	sc.add_point(Vector2(0.35, 1.0))
	sc.add_point(Vector2(1.0, 1.85))
	smoke.scale_amount_curve = sc
	var sgrad := Gradient.new()
	sgrad.offsets = PackedFloat32Array([0.0, 0.14, 0.62, 1.0])
	sgrad.colors = PackedColorArray([Color(1.0, 0.55, 0.22, 0.0), Color(0.34, 0.30, 0.26, 0.62), Color(0.48, 0.44, 0.40, 0.32), Color(0.62, 0.60, 0.56, 0.0)])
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
	root.get_tree().create_timer(2.8).timeout.connect(smoke.queue_free)

	# 6. Loud 3D explosion audio (OG explosion WAV or punchy synth fallback!)
	_play_3d_sfx("explosion.wav", pos, 3.0, randf_range(0.94, 1.06), 75.0)

	queue_free()
