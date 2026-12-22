extends Node

const COST := 4
const RADIUS := 4.5
const COOLDOWN_MS := 800
var pawn
var _ready_at := 0


func _ready() -> void:
	pawn = get_parent()
	set_multiplayer_authority(1)


func _equipped() -> bool:
	return pawn.current_weapon == 8 and pawn.has_weapon(8) and not pawn.is_dead and pawn._force.blinded_timer <= 0


func fire(focused: bool) -> void:
	if not _equipped() or pawn._fire_cooldown > 0:
		return
	if pawn.power_cells < COST:
		pawn._arena_audio.play("weapon", "td_beep.wav", -6.0)
		return
	var camera: Camera3D = pawn.camera
	var aim := camera.global_position - camera.global_basis.z * 240.0
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, aim, 0xffffffff, [pawn.get_rid()])
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(ray)
	aim = hit.get("position", aim)
	var parts: Dictionary = pawn._tp_blasters if pawn.is_third_person else pawn._fp_blasters
	var origin: Vector3 = parts[8].muzzle.global_position
	if (aim - origin).dot(-camera.global_basis.z) <= 0.0:
		origin = pawn.head.global_position
		if (aim - origin).dot(-camera.global_basis.z) <= 0.0:
			aim = origin - camera.global_basis.z
	pawn._fire_cooldown = COOLDOWN_MS * 0.001
	_request.rpc_id(1, origin, aim, focused, pawn._force._life)


@rpc("any_peer", "call_local", "reliable")
func _request(origin: Vector3, aim: Vector3, focused: bool, life: int) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != pawn.get_multiplayer_authority():
		return
	var now := Time.get_ticks_msec()
	if now < _ready_at or not _equipped() or pawn.power_cells < COST or life != pawn._force._life:
		return
	var eye: Vector3 = pawn.head.global_position
	if not origin.is_finite() or not aim.is_finite() or eye.distance_to(aim) > 260:
		return
	var ray := PhysicsRayQueryParameters3D.create(eye, origin, 0xffffffff, [pawn.get_rid()])
	if eye.distance_to(origin) > 1.6 or not pawn.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		origin = eye
	var direction := origin.direction_to(aim)
	if not direction.is_normalized():
		return
	_ready_at = now + COOLDOWN_MS
	var end := origin + direction * 240.0
	var space: PhysicsDirectSpaceState3D = pawn.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, end, 0xffffffff, [pawn.get_rid()]))
	if not hit.is_empty():
		end = hit.position
	_show.rpc(origin, end, focused, not hit.is_empty(), pawn.power_cells - COST)
	if not hit.is_empty():
		_impact(end + hit.normal * 0.04, direction, hit.collider, focused)


func _impact(point: Vector3, direction: Vector3, direct: Object, focused: bool) -> void:
	for body in get_tree().get_nodes_in_group("players"):
		if body.multiplayer != multiplayer or body.is_dead:
			continue
		var strength := 1.0
		var push := direction
		if body != direct:
			if focused:
				continue
			var center: Vector3 = body.global_position + Vector3.UP * 0.85
			strength -= point.distance_to(center) / RADIUS
			if strength <= 0:
				continue
			var ray := PhysicsRayQueryParameters3D.create(point, center)
			var blocker: Dictionary = body.get_world_3d().direct_space_state.intersect_ray(ray)
			if not blocker.is_empty() and blocker.collider != body:
				continue
			push = point.direction_to(center)
		body.take_damage((100.0 if focused else 80.0) * strength, pawn.get_multiplayer_authority(), "Concussion Rifle")
		push.y = maxf(push.y, 0.25)
		pawn._force._push(body, push.normalized() * strength * 14.0)


@rpc("authority", "call_local", "reliable")
func _show(origin: Vector3, end: Vector3, focused: bool, impact: bool, remaining: int) -> void:
	pawn.power_cells = remaining
	pawn._arena_audio.play("weapon", "concuss5.wav" if focused else "concuss1.wav", -3.0, "rifle_fire.wav")
	if pawn.current_weapon == 8:
		pawn._flash(8)
		pawn._recoil_kick = 1.65
		pawn._idle_timer = 0.0
	var length := origin.distance_to(end)
	if length > 0.001:
		var beam := CylinderMesh.new()
		beam.top_radius = 0.022 if focused else 0.08
		beam.bottom_radius = beam.top_radius
		beam.height = length
		var trail := _effect(beam, origin.lerp(end, 0.5), 0.12)
		var axis := origin.direction_to(end)
		trail.quaternion = Quaternion(Vector3.UP, axis)
	if impact:
		var wave := _effect(SphereMesh.new(), end, 0.24)
		wave.create_tween().tween_property(wave, "scale", Vector3.ONE * (1.5 if focused else RADIUS * 2), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _effect(mesh: Mesh, point: Vector3, duration: float) -> MeshInstance3D:
	var fx := MeshInstance3D.new()
	fx.top_level = true
	fx.mesh = mesh
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(0.22, 0.73, 1.0, 0.8)
	fx.material_override = mat
	add_child(fx)
	fx.global_position = point
	var fade := fx.create_tween()
	fade.tween_property(mat, "albedo_color:a", 0.0, duration)
	fade.tween_callback(fx.queue_free)
	return fx
