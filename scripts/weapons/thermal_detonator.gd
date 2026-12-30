extends Node3D

const JKAudio := preload("res://scripts/audio/jk_audio.gd")
const BlastMark := preload("res://scripts/weapons/blast_mark.gd")
const SCORCH_SHADER := preload("res://shaders/blaster_scorch.gdshader")
const SMOKE_SHADER := preload("res://shaders/soft_smoke_puff.gdshader")
const BURST_SHADER := preload("res://shaders/plasma_impact_burst.gdshader")
const RIPPLE_SHADER := preload("res://shaders/water_ripple_ring.gdshader")
const FIREBALL_SHADER := preload("res://shaders/thermal_fireball.gdshader")
const SHOCKWAVE_SHADER := preload("res://shaders/shockwave_ring.gdshader")

const DETONATOR_GLB_PATH := "res://assets/models/weapons/thermal_D_playerhand.glb"

# Classic OG JK: Dark Forces II Thermal Detonator:
# - Custom 3D thermal_D_playerhand.glb sphere with glowing blinking red activation LED
# - Timed Mode (default): ~2.7s fuse (or remaining cooked fuse), metallic bounces, accelerating 3D warning beeps
# - Impact Mode (RMB while charging G): explodes immediately on first contact!
var velocity: Vector3 = Vector3.ZERO
var gravity: float = 24.0
var fuse_time: float = 2.65
var impact_mode: bool = false
var blast_radius: float = 8.5
var max_damage: float = 95.0
var thrower_rid: RID
var attacker_peer_id: int = 0

var _led_mat: StandardMaterial3D
var _led_light: OmniLight3D
var _beep_timer: float = 0.08
var _led_on_timer: float = 0.0
var _exploded: bool = false
var _bounce_cooldown: float = 0.0


func setup(start_pos: Vector3, init_vel: Vector3, p_thrower_rid: RID, p_impact_mode: bool = false, p_fuse_override: float = -1.0, p_attacker_id: int = 0) -> void:
	add_to_group("force_projectile")
	global_position = start_pos
	velocity = init_vel
	thrower_rid = p_thrower_rid
	attacker_peer_id = p_attacker_id
	impact_mode = p_impact_mode
	if p_fuse_override >= 0.0:
		fuse_time = p_fuse_override
	else:
		fuse_time = 4.5 if impact_mode else 2.65
	if fuse_time <= 0.02:
		_detonate()
		return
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
	sfx.bus = &"SFX"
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


func _find_water_surface_y(pos: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	if space == null:
		return -9999.0
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0.0, 14.0, 0.0), pos - Vector3(0.0, 1.2, 0.0))
	q.collide_with_areas = true
	q.collide_with_bodies = false
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		var col: Object = hit.get("collider", null)
		if col is Node and "water" in (col as Node).name.to_lower():
			var hit_y: float = (hit["position"] as Vector3).y
			if pos.y <= hit_y + 0.65:
				return hit_y
	return -9999.0


func _detonate() -> void:
	_exploded = true
	var root := get_tree().current_scene
	if root == null:
		queue_free()
		return

	var pos := global_position

	# 1. Splash damage, knockback & distance-scaled camera shake to all nearby players
	for node in get_tree().get_nodes_in_group("players"):
		if node is Node3D:
			var dist := (node as Node3D).global_position.distance_to(pos)
			if dist < blast_radius:
				var falloff := clampf(1.0 - (dist / blast_radius), 0.15, 1.0)
				if node.has_method("take_damage"):
					node.call("take_damage", max_damage * falloff, attacker_peer_id, "Thermal Detonator")
				if node is CharacterBody3D:
					var push_dir := ((node as Node3D).global_position + Vector3(0.0, 0.85, 0.0) - pos).normalized()
					(node as CharacterBody3D).velocity += push_dir * (13.5 * falloff)
			if dist < 24.0 and node.has_method("add_camera_shake"):
				var shake := clampf(1.0 - (dist / 24.0), 0.0, 1.0)
				node.call("add_camera_shake", shake * shake * 0.55)

	_blast_effects(root, pos, "explosion.wav")


func _blast_effects(root: Node, pos: Vector3, sound: String) -> void:
	# Check if detonating inside or right on the oasis water -> towering water geyser!
	var water_y := _find_water_surface_y(pos)
	if water_y > -9000.0:
		var hit_pt := Vector3(pos.x, water_y, pos.z)
		get_tree().call_group("force_water", "add_water_wave", hit_pt, Vector2.ZERO, 1.85, 2.3)
		_spawn_water_geyser(root, hit_pt)
		_play_3d_sfx("water_splash.wav", Vector3(pos.x, water_y, pos.z), 3.0, randf_range(0.68, 0.80), 65.0)
		_play_3d_sfx(sound, pos, 1.5, randf_range(0.76, 0.86), 70.0)
		queue_free()
		return

	# 2. Movie-grade Star Wars Thermal Detonator: Boiling Volumetric Fireball + Starburst + Supersonic Shockwave!
	var holder := Node3D.new()
	root.add_child(holder)
	holder.global_position = pos + Vector3(0.0, 0.30, 0.0)

	# 2a. Primary boiling turbulent fireball (custom 3D-noise vertex displacement + blackbody heat shader!)
	var fb_main := MeshInstance3D.new()
	var fb_mesh := SphereMesh.new()
	fb_mesh.radius = 0.65
	fb_mesh.height = 1.30
	fb_mesh.radial_segments = 24
	fb_mesh.rings = 14
	var fb_mat := ShaderMaterial.new()
	fb_mat.shader = FIREBALL_SHADER
	fb_mat.set_shader_parameter("progress", 0.0)
	fb_mat.set_shader_parameter("seed", randf_range(0.0, 80.0))
	fb_main.mesh = fb_mesh
	fb_main.material_override = fb_mat
	fb_main.scale = Vector3.ONE * 0.45
	fb_main.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(fb_main)

	# 2b. Secondary rising turbulent flame crown for asymmetric organic silhouette
	var fb_top := MeshInstance3D.new()
	var fb_mat2 := ShaderMaterial.new()
	fb_mat2.shader = FIREBALL_SHADER
	fb_mat2.set_shader_parameter("progress", 0.08)
	fb_mat2.set_shader_parameter("seed", randf_range(80.0, 160.0))
	fb_top.mesh = fb_mesh
	fb_top.material_override = fb_mat2
	fb_top.position = Vector3(randf_range(-0.25, 0.25), 0.35, randf_range(-0.25, 0.25))
	fb_top.scale = Vector3.ONE * 0.35
	fb_top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(fb_top)

	# 2c. Blinding initial plasma starburst billboard
	var burst := MeshInstance3D.new()
	var bq := QuadMesh.new()
	bq.size = Vector2(6.2, 6.2)
	burst.mesh = bq
	var bmat := ShaderMaterial.new()
	bmat.shader = BURST_SHADER
	bmat.set_shader_parameter("progress", 0.0)
	bmat.set_shader_parameter("seed", randf_range(0.0, 50.0))
	bmat.set_shader_parameter("burst_color", Vector3(1.0, 0.54, 0.14))
	burst.material_override = bmat
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(burst)

	# 2d. Supersonic jagged Star Wars concussion shockwave disc!
	var wave := MeshInstance3D.new()
	var wq := QuadMesh.new()
	wq.size = Vector2(12.5, 12.5)
	wave.mesh = wq
	var wmat := ShaderMaterial.new()
	wmat.shader = SHOCKWAVE_SHADER
	wmat.set_shader_parameter("progress", 0.0)
	wmat.set_shader_parameter("seed", randf_range(0.0, 50.0))
	wmat.set_shader_parameter("wave_color", Vector3(1.0, 0.62, 0.20))
	wave.material_override = wmat
	wave.rotation_degrees = Vector3(-90.0, randf_range(0.0, 360.0), 0.0)
	wave.position = Vector3(0.0, 0.05, 0.0)
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(wave)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.60, 0.22, 1.0)
	light.light_energy = 12.0
	light.omni_range = 22.0
	light.shadow_enabled = false
	holder.add_child(light)

	var tw := holder.create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(v: float): bmat.set_shader_parameter("progress", v), 0.0, 1.0, 0.34)
	tw.tween_method(func(v: float): fb_mat.set_shader_parameter("progress", v), 0.0, 1.0, 0.92)
	tw.tween_method(func(v: float): fb_mat2.set_shader_parameter("progress", v), 0.05, 1.0, 1.05)
	tw.tween_method(func(v: float): wmat.set_shader_parameter("progress", v), 0.0, 1.0, 0.48)
	tw.tween_property(fb_main, "scale", Vector3(3.3, 3.0, 3.3), 0.78).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(fb_main, "position:y", 1.15, 0.92).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(fb_top, "scale", Vector3(2.8, 3.4, 2.8), 0.95).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(fb_top, "position:y", 2.4, 1.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(light, "light_energy", 0.0, 0.55)
	tw.chain().tween_callback(holder.queue_free)

	# 3. Ground molten blast scorch crater if near a floor
	var space := get_world_3d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0.0, 0.35, 0.0), pos - Vector3(0.0, 2.2, 0.0))
		var ghit := space.intersect_ray(q)
		var patch: ArrayMesh
		var indexed: bool = not ghit.is_empty() and ghit.collider.has_meta("oasis_faces")
		if indexed:
			patch = BlastMark.terrain(ghit.collider.get_meta("oasis_faces"), ghit.position)
		elif not ghit.is_empty():
			patch = BlastMark.project(space, ghit.position, ghit.normal)
		if patch:
			var scorch := MeshInstance3D.new()
			scorch.mesh = patch
			scorch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var scmat := ShaderMaterial.new()
			scmat.shader = SCORCH_SHADER
			if indexed:
				scmat.set_shader_parameter("terrain_radius", BlastMark.SIZE * 0.5)
			scmat.set_shader_parameter("heat", 1.0)
			scmat.set_shader_parameter("fade", 1.0)
			scmat.set_shader_parameter("seed", randf_range(0.0, 50.0))
			scorch.material_override = scmat
			root.add_child(scorch)
			scorch.global_position = ghit.position
			var stw := scorch.create_tween()
			stw.tween_method(func(v: float): scmat.set_shader_parameter("heat", v), 1.0, 0.0, 3.8)
			stw.tween_interval(14.0)
			stw.tween_method(func(v: float): scmat.set_shader_parameter("fade", v), 1.0, 0.0, 3.0)
			stw.tween_callback(scorch.queue_free)

	# 4. High-speed fiery spark streaks
	var sparks := CPUParticles3D.new()
	sparks.emitting = false
	sparks.one_shot = true
	sparks.explosiveness = 0.96
	sparks.amount = 60
	sparks.lifetime = 0.82
	sparks.particle_flag_align_y = true
	sparks.direction = Vector3.UP
	sparks.spread = 88.0
	sparks.initial_velocity_min = 7.5
	sparks.initial_velocity_max = 21.0
	sparks.gravity = Vector3(0.0, -17.0, 0.0)
	sparks.scale_amount_min = 0.85
	sparks.scale_amount_max = 1.80
	var sp_grad := Gradient.new()
	sp_grad.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	sp_grad.colors = PackedColorArray([Color(1.0, 0.96, 0.78, 1.0), Color(1.0, 0.48, 0.10, 0.95), Color(0.85, 0.14, 0.02, 0.0)])
	sparks.color_ramp = sp_grad
	var sp_mesh := BoxMesh.new()
	sp_mesh.size = Vector3(0.024, 0.34, 0.024)
	var sp_mat := StandardMaterial3D.new()
	sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sp_mat.vertex_color_use_as_albedo = true
	sp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sp_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sp_mesh.material = sp_mat
	sparks.mesh = sp_mesh
	root.add_child(sparks)
	sparks.global_position = pos + Vector3(0.0, 0.25, 0.0)
	sparks.emitting = true
	root.get_tree().create_timer(1.15).timeout.connect(sparks.queue_free)

	# 5. Rolling fire-to-charcoal-soot mushroom plume
	var smoke := CPUParticles3D.new()
	smoke.emitting = false
	smoke.one_shot = true
	smoke.explosiveness = 0.78
	smoke.amount = 26
	smoke.lifetime = 2.8
	smoke.direction = Vector3.UP
	smoke.spread = 58.0
	smoke.initial_velocity_min = 1.8
	smoke.initial_velocity_max = 5.6
	smoke.gravity = Vector3(0.0, 0.85, 0.0)
	smoke.damping_min = 0.9
	smoke.damping_max = 1.7
	smoke.scale_amount_min = 1.4
	smoke.scale_amount_max = 2.8
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.38))
	sc.add_point(Vector2(0.32, 1.0))
	sc.add_point(Vector2(1.0, 2.0))
	smoke.scale_amount_curve = sc
	var sgrad := Gradient.new()
	sgrad.offsets = PackedFloat32Array([0.0, 0.12, 0.34, 0.72, 1.0])
	sgrad.colors = PackedColorArray([
		Color(1.0, 0.72, 0.24, 0.0),
		Color(1.0, 0.42, 0.08, 0.78),
		Color(0.16, 0.14, 0.13, 0.74),
		Color(0.34, 0.32, 0.30, 0.36),
		Color(0.55, 0.53, 0.50, 0.0)
	])
	smoke.color_ramp = sgrad
	var squad := QuadMesh.new()
	squad.size = Vector2(1.0, 1.0)
	var smat_sh := ShaderMaterial.new()
	smat_sh.shader = SMOKE_SHADER
	squad.material = smat_sh
	smoke.mesh = squad
	root.add_child(smoke)
	smoke.global_position = pos + Vector3(0.0, 0.35, 0.0)
	smoke.emitting = true
	root.get_tree().create_timer(3.2).timeout.connect(smoke.queue_free)

	# 6. Drifting glowing embers swirling up in the thermal updraft
	var embers := CPUParticles3D.new()
	embers.emitting = false
	embers.one_shot = true
	embers.explosiveness = 0.72
	embers.amount = 28
	embers.lifetime = 2.4
	embers.direction = Vector3.UP
	embers.spread = 70.0
	embers.initial_velocity_min = 1.6
	embers.initial_velocity_max = 5.2
	embers.gravity = Vector3(0.0, 1.1, 0.0)
	embers.damping_min = 1.0
	embers.damping_max = 1.8
	embers.scale_amount_min = 0.6
	embers.scale_amount_max = 1.4
	var egrad := Gradient.new()
	egrad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	egrad.colors = PackedColorArray([Color(1.0, 0.90, 0.50, 1.0), Color(1.0, 0.40, 0.06, 0.95), Color(0.8, 0.12, 0.02, 0.0)])
	embers.color_ramp = egrad
	var emesh := QuadMesh.new()
	emesh.size = Vector2(0.07, 0.07)
	var emat := StandardMaterial3D.new()
	emat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	emat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	emat.vertex_color_use_as_albedo = true
	emat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	emat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	emesh.material = emat
	embers.mesh = emesh
	root.add_child(embers)
	embers.global_position = pos + Vector3(0.0, 0.45, 0.0)
	embers.emitting = true
	root.get_tree().create_timer(2.8).timeout.connect(embers.queue_free)

	# 7. Loud 3D explosion audio (OG explosion WAV or punchy synth fallback!)
	if not sound.is_empty():
		_play_3d_sfx(sound, pos, 3.0, randf_range(0.94, 1.06), 75.0)

	queue_free()


func _spawn_water_geyser(root: Node, surface_pos: Vector3) -> void:
	# 1. Giant expanding organic water shockwave ripple on the oasis surface
	var r_mesh := MeshInstance3D.new()
	var rq := QuadMesh.new()
	rq.size = Vector2(9.5, 9.5)
	r_mesh.mesh = rq
	var rmat := ShaderMaterial.new()
	rmat.shader = RIPPLE_SHADER
	rmat.set_shader_parameter("progress", 0.0)
	rmat.set_shader_parameter("seed", randf_range(0.0, 50.0))
	r_mesh.material_override = rmat
	r_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(r_mesh)
	r_mesh.global_position = surface_pos + Vector3(0.0, 0.04, 0.0)
	r_mesh.rotation_degrees = Vector3(-90.0, randf_range(0.0, 360.0), 0.0)
	var rtw := r_mesh.create_tween()
	rtw.tween_method(func(v: float): rmat.set_shader_parameter("progress", v), 0.0, 1.0, 1.45)
	rtw.tween_callback(r_mesh.queue_free)

	# 2. Towering foamy water droplet column shooting 11m skyward!
	var drops := CPUParticles3D.new()
	drops.emitting = false
	drops.one_shot = true
	drops.explosiveness = 0.90
	drops.amount = 64
	drops.lifetime = 1.45
	drops.particle_flag_align_y = true
	drops.direction = Vector3.UP
	drops.spread = 28.0
	drops.initial_velocity_min = 7.5
	drops.initial_velocity_max = 15.5
	drops.gravity = Vector3(0.0, -18.0, 0.0)
	drops.scale_amount_min = 0.8
	drops.scale_amount_max = 1.8
	var dgrad := Gradient.new()
	dgrad.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	dgrad.colors = PackedColorArray([Color(0.92, 0.98, 1.0, 0.92), Color(0.76, 0.92, 0.98, 0.72), Color(0.70, 0.90, 0.98, 0.0)])
	drops.color_ramp = dgrad
	var dmesh := BoxMesh.new()
	dmesh.size = Vector3(0.08, 0.42, 0.08)
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.vertex_color_use_as_albedo = true
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmesh.material = dmat
	drops.mesh = dmesh
	root.add_child(drops)
	drops.global_position = surface_pos + Vector3(0.0, 0.15, 0.0)
	drops.emitting = true
	root.get_tree().create_timer(1.8).timeout.connect(drops.queue_free)

	# 3. Billowing white-aqua steam & spray cloud
	var mist := CPUParticles3D.new()
	mist.emitting = false
	mist.one_shot = true
	mist.explosiveness = 0.85
	mist.amount = 22
	mist.lifetime = 1.9
	mist.direction = Vector3.UP
	mist.spread = 40.0
	mist.initial_velocity_min = 3.0
	mist.initial_velocity_max = 7.5
	mist.gravity = Vector3(0.0, -3.5, 0.0)
	mist.damping_min = 1.0
	mist.damping_max = 1.8
	mist.scale_amount_min = 1.4
	mist.scale_amount_max = 2.8
	var mgrad := Gradient.new()
	mgrad.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	mgrad.colors = PackedColorArray([Color(0.95, 0.99, 1.0, 0.0), Color(0.84, 0.95, 0.99, 0.65), Color(0.88, 0.97, 1.0, 0.0)])
	mist.color_ramp = mgrad
	var mq := QuadMesh.new()
	mq.size = Vector2(1.0, 1.0)
	var msh := ShaderMaterial.new()
	msh.shader = SMOKE_SHADER
	mq.material = msh
	mist.mesh = mq
	root.add_child(mist)
	mist.global_position = surface_pos + Vector3(0.0, 0.4, 0.0)
	mist.emitting = true
	root.get_tree().create_timer(2.3).timeout.connect(mist.queue_free)
