extends "res://scripts/weapons/thermal_detonator.gd"

const SPEED := 38.0
const FUSE := 3.0
const RADIUS := 5.5
const DAMAGE := 100.0
var serial: int
var sticky: bool
var attached := false
var remaining := 6.0
var target
var target_life: int
var offset: Vector3
var flight: AudioStreamPlayer3D
var exhaust: MeshInstance3D


func launch(id: int, origin: Vector3, direction: Vector3, delayed: bool, pawn) -> void:
	serial = id
	sticky = delayed
	thrower_rid = pawn.get_rid()
	attacker_peer_id = pawn.get_multiplayer_authority()
	velocity = direction * SPEED
	top_level = true
	global_position = origin
	look_at(origin + direction, Vector3.RIGHT if absf(direction.y) > 0.99 else Vector3.UP)
	var model := preload("res://railcharge.glb").instantiate() as Node3D
	model.position.y = -0.03
	_disable_shadows_recursive(model)
	add_child(model)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffad39")
	lamp.light_energy = 1.6
	lamp.omni_range = 1.8
	lamp.position.z = 0.1
	add_child(lamp)
	exhaust = MeshInstance3D.new()
	var glow := SphereMesh.new()
	glow.radial_segments = 8
	glow.rings = 4
	var amber := StandardMaterial3D.new()
	amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amber.albedo_color = Color(1.8, 0.65, 0.1)
	glow.material = amber
	exhaust.mesh = glow
	exhaust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	exhaust.scale = Vector3(0.05, 0.05, 0.32)
	exhaust.position.z = 0.22
	add_child(exhaust)
	flight = AudioStreamPlayer3D.new()
	add_child(flight)
	flight.bus = &"SFX"
	flight.stream = JKAudio.load_wav("railchargefly01.wav", true)
	if flight.stream:
		flight.play()


func attach(point: Vector3, normal: Vector3, target_id: int, anchor: Vector3) -> void:
	attached = true
	remaining = FUSE
	global_position = point + normal * 0.07
	flight.stop()
	exhaust.hide()
	_play_3d_sfx("railchargeattach.wav", global_position, 0, 1, 50)
	if target_id:
		for body in get_tree().get_nodes_in_group("players"):
			if body.multiplayer == multiplayer and body.get_multiplayer_authority() == target_id:
				target = body
				target_life = body._force._life
				offset = anchor
				break


func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	remaining -= delta
	if attached:
		if is_instance_valid(target) and not target.is_dead and target._force._life == target_life:
			global_position = target.to_global(offset)
		else:
			target = null
		if remaining <= 1.0 and remaining + delta > 1.0:
			_play_3d_sfx("railchargearm01.wav", global_position, 0, 1, 50)
		if multiplayer.is_server() and remaining <= 0:
			_explode(target)
		return
	if remaining <= 0:
		if multiplayer.is_server():
			get_parent().finish.rpc(serial, global_position, false)
		return
	var destination := global_position + velocity * delta
	if multiplayer.is_server():
		var ray := PhysicsRayQueryParameters3D.create(global_position, destination, 0xffffffff, [thrower_rid])
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			if sticky:
				var victim: int = hit.collider.get_multiplayer_authority() if hit.collider.is_in_group("players") else 0
				var anchor: Vector3 = hit.collider.to_local(hit.position + hit.normal * 0.07) if victim else Vector3.ZERO
				get_parent().attach.rpc(serial, hit.position, hit.normal, victim, anchor)
			else:
				global_position = hit.position + hit.normal * 0.03
				_explode(hit.collider)
			return
	global_position = destination


func _explode(direct) -> void:
	var pawn = get_parent().pawn
	for body in get_tree().get_nodes_in_group("players"):
		if body.multiplayer != multiplayer or body.is_dead:
			continue
		var point: Vector3 = body.global_position + Vector3.UP * 0.85
		var strength := 1.0
		if body != direct:
			strength -= global_position.distance_to(point) / RADIUS
			if strength <= 0:
				continue
			var ray := PhysicsRayQueryParameters3D.create(global_position, point)
			var hit := get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty() and hit.collider != body:
				continue
		body.take_damage(DAMAGE * strength, attacker_peer_id, "Rail Detonator")
		var push := global_position.direction_to(point)
		push.y = maxf(push.y, 0.3)
		pawn._force._push(body, push.normalized() * strength * 15.0)
	get_parent().finish.rpc(serial, global_position, true)


func burst(point: Vector3) -> void:
	global_position = point
	for body in get_tree().get_nodes_in_group("players"):
		if body.multiplayer == multiplayer and body.is_multiplayer_authority():
			body.add_camera_shake(0.55 * maxf(0, 1 - point.distance_to(body.global_position) / 24.0))
	var scene := get_tree().current_scene
	if scene:
		_blast_effects(scene, point, "expl_07.wav" if JKAudio.load_wav("expl_07.wav") else "explosion.wav")
	else:
		queue_free()
