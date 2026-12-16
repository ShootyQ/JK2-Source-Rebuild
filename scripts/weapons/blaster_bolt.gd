extends Node3D

# Classic Star Wars glowing plasma blaster bolt with ray-swept hit detection & spark impact!
var velocity: Vector3 = Vector3.ZERO
var bolt_color: Color = Color(1.0, 0.14, 0.08)
var damage: float = 18.0
var shooter_rid: RID
var _life: float = 2.6


func setup(start_pos: Vector3, dir: Vector3, speed: float, p_color: Color, p_damage: float, p_shooter_rid: RID) -> void:
	global_position = start_pos
	velocity = dir.normalized() * speed
	bolt_color = p_color
	damage = p_damage
	shooter_rid = p_shooter_rid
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
	light.light_energy = 1.8
	light.omni_range = 4.5
	light.shadow_enabled = false
	add_child(light)


func _physics_process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return

	var from_pos := global_position
	var to_pos := from_pos + velocity * delta

	var space := get_world_3d().direct_space_state
	if space != null:
		var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos)
		if shooter_rid.is_valid():
			query.exclude = [shooter_rid]
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			var hit_pos: Vector3 = hit["position"]
			var hit_normal: Vector3 = hit["normal"]
			var collider: Object = hit["collider"]
			if collider != null and collider.has_method("take_damage"):
				collider.call("take_damage", damage)
			_spawn_impact_sparks(hit_pos + hit_normal * 0.04, hit_normal)
			queue_free()
			return

	global_position = to_pos


func _spawn_impact_sparks(pos: Vector3, normal: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 14
	p.lifetime = 0.32
	p.direction = normal
	p.spread = 65.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 8.5
	p.gravity = Vector3(0.0, -14.0, 0.0)
	p.scale_amount_min = 0.03
	p.scale_amount_max = 0.07

	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.5
	spark_mesh.height = 1.0
	spark_mesh.radial_segments = 6
	spark_mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.65, 0.25, 1.0)
	spark_mesh.material = mat
	p.mesh = spark_mesh

	get_tree().current_scene.add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(0.6).timeout.connect(p.queue_free)
